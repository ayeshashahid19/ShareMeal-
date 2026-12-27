import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:sharemeal/domain/donation_filter.dart';
import 'package:sharemeal/domain/workflow.dart';
import 'package:sharemeal/models/donation.dart';
import 'package:sharemeal/models/enums.dart';

const fresh = FoodStock(
  available: 10,
  reserved: 0,
  delivered: 0,
  status: DonationStatus.available,
);
final throwsRule = throwsA(isA<WorkflowException>());

void main() {
  group('reservation', () {
    test('moves stock from available to reserved', () {
      final s = fresh.reserve(4);
      expect((s.available, s.reserved, s.delivered), (6, 4, 0));
      expect(s.status, DonationStatus.available);
    });
    test('reserving everything marks it fully reserved', () {
      expect(fresh.reserve(10).status, DonationStatus.reserved);
    });
    test('refuses too much, zero and negative amounts', () {
      expect(() => fresh.reserve(11), throwsRule);
      expect(() => fresh.reserve(0), throwsRule);
      expect(() => fresh.reserve(-1), throwsRule);
      expect(() => fresh.reserve(6).reserve(5), throwsRule);
    });
    test('refuses closed donations', () {
      const closed = FoodStock(
        available: 5,
        reserved: 0,
        delivered: 0,
        status: DonationStatus.closed,
      );
      expect(() => closed.reserve(1), throwsRule);
    });
    test('cancelling returns the food', () {
      final s = fresh.reserve(10).release(10);
      expect(s.available, 10);
      expect(s.status, DonationStatus.available);
      expect(() => fresh.release(1), throwsRule);
    });
    test('completes only when nothing is left', () {
      final half = fresh.reserve(4).complete(4);
      expect(half.status, DonationStatus.available);
      final all = half.reserve(6).complete(6);
      expect(all.status, DonationStatus.completed);
      expect(() => all.complete(1), throwsRule);
    });
    test('total never changes', () {
      var s = fresh;
      for (final step in <FoodStock Function(FoodStock)>[
        (s) => s.reserve(3),
        (s) => s.reserve(5),
        (s) => s.release(3),
        (s) => s.complete(5),
      ]) {
        s = step(s);
        expect(s.total, 10);
      }
    });
  });

  group('request status', () {
    test('follows the approved path', () {
      expect(
        Workflow.canMoveRequest(RequestStatus.pending, RequestStatus.approved),
        isTrue,
      );
      expect(
        Workflow.canMoveRequest(RequestStatus.approved, RequestStatus.delivery),
        isTrue,
      );
      expect(
        Workflow.canMoveRequest(
          RequestStatus.delivery,
          RequestStatus.completed,
        ),
        isTrue,
      );
    });
    test('cannot skip approval or leave a final state', () {
      expect(
        Workflow.canMoveRequest(RequestStatus.pending, RequestStatus.completed),
        isFalse,
      );
      expect(
        Workflow.canMoveRequest(
          RequestStatus.approved,
          RequestStatus.completed,
        ),
        isFalse,
      );
      for (final to in RequestStatus.values) {
        expect(Workflow.canMoveRequest(RequestStatus.completed, to), isFalse);
        expect(Workflow.canMoveRequest(RequestStatus.rejected, to), isFalse);
      }
    });
    test('the same step twice is refused', () {
      expect(
        () => Workflow.requireRequestMove(
          RequestStatus.approved,
          RequestStatus.approved,
        ),
        throwsRule,
      );
    });
  });

  group('volunteer delivery', () {
    test('must go through every step', () {
      const path = [
        DeliveryStatus.open,
        DeliveryStatus.accepted,
        DeliveryStatus.pickedUp,
        DeliveryStatus.delivered,
        DeliveryStatus.verified,
      ];
      for (var i = 0; i < path.length; i++) {
        for (var j = i + 1; j < path.length; j++) {
          expect(Workflow.canMoveDelivery(path[i], path[j]), j == i + 1);
        }
      }
    });
    test('a verified delivery is final, so it cannot count twice', () {
      for (final to in DeliveryStatus.values) {
        expect(Workflow.canMoveDelivery(DeliveryStatus.verified, to), isFalse);
      }
    });
  });

  test('certificates need 1 and 50 verified deliveries', () {
    bool first(int n) =>
        Workflow.isCertificateEligible(CertificateKind.firstDelivery, n);
    bool fifty(int n) =>
        Workflow.isCertificateEligible(CertificateKind.fiftyDeliveries, n);
    expect([first(0), first(1), first(50)], [false, true, true]);
    expect([fifty(1), fifty(49), fifty(50)], [false, false, true]);
  });

  test('each certificate has its own document', () {
    for (final kind in CertificateKind.values) {
      expect(CertificateKind.fromDocumentId(kind.documentId('v1')), kind);
    }
    // Certificates made before the first-delivery one existed stay valid.
    expect(CertificateKind.fiftyDeliveries.documentId('v1'), 'v1');
  });

  group('finding donations', () {
    final now = DateTime(2026, 1, 1, 12);
    Donation make(
      String id, {
      LatLng? at,
      String category = 'Bakery',
      int hours = 5,
      int available = 5,
    }) => Donation(
      id: id,
      restaurantId: 'r',
      restaurantName: 'Green Bowl',
      title: 'Food $id',
      category: category,
      totalQuantity: 5,
      availableQuantity: available,
      unit: 'kg',
      preparedAt: now,
      expiresAt: now.add(const Duration(days: 1)),
      pickupDeadline: now.add(Duration(hours: hours)),
      address: 'Street',
      city: 'Lahore',
      location: at,
    );
    const here = LatLng(31.52, 74.35);
    final all = [
      make('nowhere'),
      make('far', at: const LatLng(31.70, 74.35)),
      make('near', at: const LatLng(31.521, 74.35)),
      make('expired', at: here, hours: -1),
      make('empty', at: here, available: 0),
      make('dairy', at: const LatLng(31.54, 74.35), category: 'Dairy'),
    ];
    List<String> ids(DonationFilter f, [LatLng? origin = here]) =>
        f.apply(all, now, origin).map((d) => d.id).toList();

    test('nearest first; expired and empty are hidden', () {
      expect(ids(const DonationFilter()), ['near', 'dairy', 'far', 'nowhere']);
    });
    test('distance and category filters', () {
      expect(ids(const DonationFilter(maxKm: 5)), ['near', 'dairy']);
      expect(ids(const DonationFilter(category: 'Dairy')), ['dairy']);
    });
    test('search covers restaurant and city', () {
      expect(ids(const DonationFilter(query: 'green LAHORE near')), ['near']);
      expect(ids(const DonationFilter(query: 'karachi')), isEmpty);
    });
    test('works without a location', () {
      expect(ids(const DonationFilter(maxKm: 5), null), hasLength(4));
    });
  });
}
