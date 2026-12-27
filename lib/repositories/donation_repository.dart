import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/donation.dart';
import '../models/enums.dart';
import '../models/json.dart';

class DonationInput {
  const DonationInput({
    required this.title,
    required this.category,
    required this.description,
    required this.quantity,
    required this.unit,
    required this.preparedAt,
    required this.expiresAt,
    required this.pickupDeadline,
    required this.storage,
    required this.allergens,
    required this.imageUrl,
    required this.address,
    required this.city,
    required this.area,
    required this.location,
  });

  final String title;
  final String category;
  final String description;
  final int quantity;
  final String unit;
  final DateTime preparedAt;
  final DateTime expiresAt;
  final DateTime pickupDeadline;
  final String storage;
  final String allergens;
  final String? imageUrl;
  final String address;
  final String city;
  final String area;
  final LatLng? location;

  Json toJson() => {
    'title': title,
    'category': category,
    'description': description,
    'totalQuantity': quantity,
    'availableQuantity': quantity,
    'unit': unit,
    'preparedAt': Timestamp.fromDate(preparedAt),
    'expiresAt': Timestamp.fromDate(expiresAt),
    'pickupDeadline': Timestamp.fromDate(pickupDeadline),
    'storage': storage,
    'allergens': allergens,
    'imageUrl': imageUrl,
    'address': address,
    'city': city,
    'area': area,
    'location': toGeoPoint(location),
    'updatedAt': FieldValue.serverTimestamp(),
  };
}

class DonationRepository {
  DonationRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Json> get _col => _db.collection('donations');

  Stream<Donation?> watch(String id) => _col
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Donation.fromJson(s.id, s.data()!) : null);

  Stream<List<Donation>> watchAvailable() => _list(
    _col.where('status', isEqualTo: DonationStatus.available.name).limit(200),
  );

  Stream<List<Donation>> watchByRestaurant(String id) =>
      _list(_col.where('restaurantId', isEqualTo: id).limit(200));

  Stream<List<Donation>> watchAll() =>
      _list(_col.orderBy('createdAt', descending: true).limit(200));

  Future<void> create(AppUser restaurant, DonationInput input) => _col.add({
    ...input.toJson(),
    'restaurantId': restaurant.id,
    'restaurantName': restaurant.displayName,
    'reservedQuantity': 0,
    'deliveredQuantity': 0,
    'status': DonationStatus.available.name,
    'lastRequestId': null,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> update(String id, DonationInput input) =>
      _col.doc(id).update(input.toJson());

  Future<void> close(String id) => _col.doc(id).update({
    'status': DonationStatus.closed.name,
    'updatedAt': FieldValue.serverTimestamp(),
  });

  // Newest first. Sorting here avoids needing composite indexes.
  Stream<List<Donation>> _list(Query<Json> q) => q.snapshots().map(
    (s) =>
        s.docs.map((d) => Donation.fromJson(d.id, d.data())).toList()
          ..sort((a, b) => _byNewest(a.createdAt, b.createdAt)),
  );
}

int _byNewest(DateTime? a, DateTime? b) =>
    (b ?? DateTime.now()).compareTo(a ?? DateTime.now());
