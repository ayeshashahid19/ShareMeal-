import 'package:latlong2/latlong.dart';

import '../models/donation.dart';

double distanceKm(LatLng a, LatLng b) =>
    const Distance().as(LengthUnit.Meter, a, b) / 1000;

class DonationFilter {
  const DonationFilter({this.query = '', this.category, this.maxKm});

  final String query;
  final String? category;
  final double? maxKm;

  /// Requestable donations that match, nearest first. Donations without a
  /// known distance come last, ordered by the soonest pickup deadline.
  List<Donation> apply(List<Donation> all, DateTime now, LatLng? origin) {
    final words = query.toLowerCase().split(' ').where((w) => w.isNotEmpty);
    double? km(Donation d) => origin == null || d.location == null
        ? null
        : distanceKm(origin, d.location!);

    final result = all.where((d) {
      if (!d.isRequestable(now)) return false;
      if (category != null && d.category != category) return false;
      final text =
          '${d.title} ${d.restaurantName} ${d.city} ${d.area} ${d.category}'
              .toLowerCase();
      if (!words.every(text.contains)) return false;
      if (maxKm != null && origin != null) {
        final distance = km(d);
        return distance != null && distance <= maxKm!;
      }
      return true;
    }).toList();

    result.sort((a, b) {
      final da = km(a), db = km(b);
      if (da != null && db != null && da != db) return da.compareTo(db);
      if (da == null && db != null) return 1;
      if (da != null && db == null) return -1;
      return a.pickupDeadline.compareTo(b.pickupDeadline);
    });
    return result;
  }
}
