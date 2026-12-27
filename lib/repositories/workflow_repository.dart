import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/workflow.dart';
import '../models/app_user.dart';
import '../models/delivery.dart';
import '../models/donation.dart';
import '../models/donation_request.dart';
import '../models/enums.dart';
import '../models/json.dart';
import 'notification_repository.dart';

/// The donation workflow, from request to confirmed receipt.
///
/// Every step that touches more than one document is a transaction: either all
/// changes are saved or none. firestore.rules verifies each step again, so
/// these checks give clear messages while the server gives the guarantee.
class WorkflowRepository {
  WorkflowRepository(this._db, this._notifications);
  final FirebaseFirestore _db;
  final NotificationRepository _notifications;

  CollectionReference<Json> get _requests =>
      _db.collection('donation_requests');
  CollectionReference<Json> get _deliveries => _db.collection('deliveries');
  DocumentReference<Json> _donation(String id) =>
      _db.collection('donations').doc(id);

  // ---------- reading ----------
  Stream<DonationRequest?> watchRequest(String id) => _requests
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? DonationRequest.fromJson(s.id, s.data()!) : null);

  Stream<List<DonationRequest>> watchRequestsForNgo(String id) =>
      _requestList(_requests.where('ngoId', isEqualTo: id));

  Stream<List<DonationRequest>> watchRequestsForRestaurant(String id) =>
      _requestList(_requests.where('restaurantId', isEqualTo: id));

  Stream<List<DonationRequest>> watchAllRequests() =>
      _requestList(_requests.orderBy('createdAt', descending: true));

  Stream<Delivery?> watchDelivery(String id) => _deliveries
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Delivery.fromJson(s.id, s.data()!) : null);

  Stream<List<Delivery>> watchOpenDeliveries() => _deliveryList(
    _deliveries.where('status', isEqualTo: DeliveryStatus.open.code),
  );

  Stream<List<Delivery>> watchDeliveriesForVolunteer(String id) =>
      _deliveryList(_deliveries.where('volunteerId', isEqualTo: id));

  Stream<List<Delivery>> watchAllDeliveries() =>
      _deliveryList(_deliveries.orderBy('createdAt', descending: true));

  // ---------- NGO requests food ----------
  Future<void> requestFood({
    required Donation donation,
    required AppUser ngo,
    required int quantity,
    required String note,
  }) async {
    final id = DonationRequest.idFor(donation.id, ngo.id);
    await _db.runTransaction((tx) async {
      final fresh = await _readDonation(tx, donation.id);
      final existing = await tx.get(_requests.doc(id));
      if (existing.exists) {
        final old = DonationRequest.fromJson(id, existing.data()!);
        if (old.status != RequestStatus.cancelled) {
          throw const WorkflowException(
            'You have already requested this donation.',
          );
        }
      }
      if (!fresh.isRequestable(DateTime.now())) {
        throw const WorkflowException('This donation is no longer available.');
      }
      _stock(fresh).reserve(quantity); // Validates the amount only.
      tx.set(_requests.doc(id), {
        'donationId': fresh.id,
        'donationTitle': fresh.title,
        'restaurantId': fresh.restaurantId,
        'restaurantName': fresh.restaurantName,
        'ngoId': ngo.id,
        'ngoName': ngo.displayName,
        'quantity': quantity,
        'unit': fresh.unit,
        'note': note,
        'status': RequestStatus.pending.name,
        'deliveryMethod': null,
        'scheduledAt': null,
        'pickupAddress': fresh.address,
        'pickupLocation': toGeoPoint(fresh.location),
        'pickupDeadline': Timestamp.fromDate(fresh.pickupDeadline),
        'ngoAddress': '${ngo.address}, ${ngo.city}',
        'ngoLocation': toGeoPoint(ngo.location),
        'city': fresh.city,
        'rejectReason': null,
        'completedAt': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    await _notifications.send(
      to: donation.restaurantId,
      type: 'request_received',
      title: 'New food request',
      body:
          '${ngo.displayName} requested $quantity ${donation.unit} of ${donation.title}.',
      refId: id,
    );
  }

  // ---------- restaurant decides ----------
  Future<void> approve(DonationRequest request) async {
    await _db.runTransaction((tx) async {
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.approved);
      final d = await _readDonation(tx, r.donationId);
      if (d.isExpired(DateTime.now())) {
        throw const WorkflowException('The pickup deadline has passed.');
      }
      _writeStock(tx, d.id, _stock(d).reserve(r.quantity), r.id);
      _moveRequest(tx, r.id, RequestStatus.approved);
    });
    await _notifications.send(
      to: request.ngoId,
      type: 'request_approved',
      title: 'Request approved',
      body:
          '${request.restaurantName} approved ${request.quantity} ${request.unit} of ${request.donationTitle}. Choose how to collect it.',
      refId: request.id,
    );
  }

  Future<void> reject(DonationRequest request, String reason) async {
    await _db.runTransaction((tx) async {
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.rejected);
      _moveRequest(tx, r.id, RequestStatus.rejected, {'rejectReason': reason});
    });
    await _notifications.send(
      to: request.ngoId,
      type: 'request_rejected',
      title: 'Request not approved',
      body:
          '${request.restaurantName} could not approve your request for ${request.donationTitle}.',
      refId: request.id,
    );
  }

  // ---------- NGO chooses how to collect ----------
  Future<void> scheduleSelfPickup(DonationRequest request, DateTime at) async {
    if (at.isAfter(request.pickupDeadline)) {
      throw const WorkflowException(
        'Choose a time before the pickup deadline.',
      );
    }
    await _db.runTransaction((tx) async {
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.scheduled);
      _moveRequest(tx, r.id, RequestStatus.scheduled, {
        'deliveryMethod': 'self',
        'scheduledAt': Timestamp.fromDate(at),
      });
    });
    await _notifications.send(
      to: request.restaurantId,
      type: 'pickup_scheduled',
      title: 'Pickup scheduled',
      body: '${request.ngoName} will collect ${request.donationTitle}.',
      refId: request.id,
    );
  }

  Future<void> requestVolunteer(DonationRequest request) async {
    await _db.runTransaction((tx) async {
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.delivery);
      tx.set(_deliveries.doc(r.id), {
        'requestId': r.id,
        'donationId': r.donationId,
        'donationTitle': r.donationTitle,
        'quantity': r.quantity,
        'unit': r.unit,
        'restaurantId': r.restaurantId,
        'restaurantName': r.restaurantName,
        'pickupAddress': r.pickupAddress,
        'pickupLocation': toGeoPoint(r.pickupLocation),
        'pickupDeadline': Timestamp.fromDate(r.pickupDeadline),
        'ngoId': r.ngoId,
        'ngoName': r.ngoName,
        'dropAddress': r.ngoAddress,
        'dropLocation': toGeoPoint(r.ngoLocation),
        'city': r.city,
        'volunteerId': null,
        'volunteerName': null,
        'status': DeliveryStatus.open.code,
        'proofNote': null,
        'proofImageUrl': null,
        'acceptedAt': null,
        'pickedUpAt': null,
        'deliveredAt': null,
        'verifiedAt': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _moveRequest(tx, r.id, RequestStatus.delivery, {
        'deliveryMethod': 'volunteer',
      });
    });
    await _notifications.send(
      to: request.restaurantId,
      type: 'volunteer_requested',
      title: 'Volunteer requested',
      body:
          '${request.ngoName} asked for a volunteer to collect ${request.donationTitle}.',
      refId: request.id,
    );
  }

  /// Withdraws a request and returns any reserved food to the donation.
  Future<void> cancelRequest(DonationRequest request) async {
    await _db.runTransaction((tx) async {
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.cancelled);
      if (r.status != RequestStatus.pending) {
        final d = await _readDonation(tx, r.donationId);
        if (r.status == RequestStatus.delivery) {
          final task = await _readDelivery(tx, r.id);
          if (task.status != DeliveryStatus.open) {
            throw const WorkflowException(
              'A volunteer has already accepted this delivery.',
            );
          }
          _moveDelivery(tx, r.id, DeliveryStatus.cancelled);
        }
        _writeStock(tx, d.id, _stock(d).release(r.quantity), r.id);
      }
      _moveRequest(tx, r.id, RequestStatus.cancelled);
    });
    await _notifications.send(
      to: request.restaurantId,
      type: 'request_cancelled',
      title: 'Request cancelled',
      body:
          '${request.ngoName} cancelled their request for ${request.donationTitle}.',
      refId: request.id,
    );
  }

  // ---------- volunteer ----------
  Future<void> acceptDelivery(Delivery delivery, AppUser volunteer) async {
    await _deliveryStep(
      delivery.id,
      DeliveryStatus.accepted,
      (_) => {
        'volunteerId': volunteer.id,
        'volunteerName': volunteer.name,
        'acceptedAt': FieldValue.serverTimestamp(),
      },
    );
    await _notifyBoth(
      delivery,
      'volunteer_accepted',
      'Volunteer assigned',
      '${volunteer.name} will deliver ${delivery.donationTitle}.',
    );
  }

  Future<void> releaseDelivery(Delivery delivery) async {
    // Told first: afterwards this volunteer is no longer part of the task.
    await _notifyBoth(
      delivery,
      'volunteer_released',
      'Volunteer no longer available',
      '${delivery.donationTitle} is waiting for another volunteer.',
    );
    await _deliveryStep(
      delivery.id,
      DeliveryStatus.open,
      (_) => {'volunteerId': null, 'volunteerName': null, 'acceptedAt': null},
    );
  }

  Future<void> confirmPickup(Delivery delivery) async {
    await _deliveryStep(
      delivery.id,
      DeliveryStatus.pickedUp,
      (_) => {'pickedUpAt': FieldValue.serverTimestamp()},
    );
    await _notifyBoth(
      delivery,
      'picked_up',
      'Food collected',
      '${delivery.donationTitle} is on its way to ${delivery.ngoName}.',
    );
  }

  Future<void> completeDelivery(
    Delivery delivery, {
    required String proofNote,
    String? proofImageUrl,
  }) async {
    await _deliveryStep(
      delivery.id,
      DeliveryStatus.delivered,
      (_) => {
        'proofNote': proofNote,
        'proofImageUrl': proofImageUrl,
        'deliveredAt': FieldValue.serverTimestamp(),
      },
    );
    await _notifications.send(
      to: delivery.ngoId,
      type: 'delivered',
      title: 'Food delivered',
      body: 'Please confirm that you received ${delivery.donationTitle}.',
      refId: delivery.id,
    );
  }

  // ---------- NGO confirms receipt ----------
  /// Completes the request, moves the stock and, for volunteer deliveries,
  /// credits exactly one verified delivery. All of it or none of it.
  Future<void> confirmReceipt(DonationRequest request) async {
    String? volunteerId;
    await _db.runTransaction((tx) async {
      volunteerId = null; // Transactions can retry.
      final r = await _readRequest(tx, request.id);
      Workflow.requireRequestMove(r.status, RequestStatus.completed);
      final d = await _readDonation(tx, r.donationId);
      if (r.status == RequestStatus.delivery) {
        final task = await _readDelivery(tx, r.id);
        Workflow.requireDeliveryMove(task.status, DeliveryStatus.verified);
        volunteerId = task.volunteerId;
        _moveDelivery(tx, r.id, DeliveryStatus.verified, {
          'verifiedAt': FieldValue.serverTimestamp(),
        });
        tx.update(_db.collection('users').doc(volunteerId), {
          'verifiedDeliveries': FieldValue.increment(1),
          'lastVerifiedDeliveryId': r.id,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      _writeStock(tx, d.id, _stock(d).complete(r.quantity), r.id);
      _moveRequest(tx, r.id, RequestStatus.completed, {
        'completedAt': FieldValue.serverTimestamp(),
      });
    });
    await _notifications.send(
      to: request.restaurantId,
      type: 'receipt_confirmed',
      title: 'Donation received',
      body:
          '${request.ngoName} received ${request.quantity} ${request.unit} of ${request.donationTitle}.',
      refId: request.id,
    );
    if (volunteerId != null) {
      await _notifications.send(
        to: volunteerId!,
        type: 'delivery_verified',
        title: 'Delivery verified',
        body: '${request.ngoName} confirmed your delivery. Thank you!',
        refId: request.id,
      );
    }
  }

  // ---------- helpers ----------
  FoodStock _stock(Donation d) => FoodStock(
    available: d.availableQuantity,
    reserved: d.reservedQuantity,
    delivered: d.deliveredQuantity,
    status: d.status,
  );

  Future<Donation> _readDonation(Transaction tx, String id) async {
    final s = await tx.get(_donation(id));
    if (!s.exists) throw const WorkflowException('Donation not found.');
    return Donation.fromJson(s.id, s.data()!);
  }

  Future<DonationRequest> _readRequest(Transaction tx, String id) async {
    final s = await tx.get(_requests.doc(id));
    if (!s.exists) throw const WorkflowException('Request not found.');
    return DonationRequest.fromJson(s.id, s.data()!);
  }

  Future<Delivery> _readDelivery(Transaction tx, String id) async {
    final s = await tx.get(_deliveries.doc(id));
    if (!s.exists) throw const WorkflowException('Delivery not found.');
    return Delivery.fromJson(s.id, s.data()!);
  }

  void _writeStock(Transaction tx, String id, FoodStock s, String requestId) =>
      tx.update(_donation(id), {
        'availableQuantity': s.available,
        'reservedQuantity': s.reserved,
        'deliveredQuantity': s.delivered,
        'status': s.status.name,
        'lastRequestId': requestId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  void _moveRequest(
    Transaction tx,
    String id,
    RequestStatus to, [
    Json extra = const {},
  ]) => tx.update(_requests.doc(id), {
    ...extra,
    'status': to.name,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  void _moveDelivery(
    Transaction tx,
    String id,
    DeliveryStatus to, [
    Json extra = const {},
  ]) => tx.update(_deliveries.doc(id), {
    ...extra,
    'status': to.code,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> _deliveryStep(
    String id,
    DeliveryStatus to,
    Json Function(Delivery) fields,
  ) => _db.runTransaction((tx) async {
    final Delivery d;
    try {
      d = await _readDelivery(tx, id);
    } on FirebaseException catch (e) {
      // Once someone else accepts, the task is no longer readable.
      if (e.code != 'permission-denied') rethrow;
      throw const WorkflowException(
        'Another volunteer has already taken this task.',
      );
    }
    Workflow.requireDeliveryMove(d.status, to);
    _moveDelivery(tx, id, to, fields(d));
  });

  Future<void> _notifyBoth(
    Delivery d,
    String type,
    String title,
    String body,
  ) async {
    for (final id in [d.ngoId, d.restaurantId]) {
      await _notifications.send(
        to: id,
        type: type,
        title: title,
        body: body,
        refId: d.id,
      );
    }
  }

  Stream<List<DonationRequest>> _requestList(Query<Json> q) => q
      .limit(300)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => DonationRequest.fromJson(d.id, d.data())).toList()
              ..sort((a, b) => _byNewest(a.createdAt, b.createdAt)),
      );

  Stream<List<Delivery>> _deliveryList(Query<Json> q) => q
      .limit(300)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => Delivery.fromJson(d.id, d.data())).toList()
              ..sort((a, b) => _byNewest(a.createdAt, b.createdAt)),
      );
}

int _byNewest(DateTime? a, DateTime? b) =>
    (b ?? DateTime.now()).compareTo(a ?? DateTime.now());
