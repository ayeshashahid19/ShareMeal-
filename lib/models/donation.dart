import 'package:latlong2/latlong.dart';

import 'enums.dart';
import 'json.dart';

class Donation {
  const Donation({
    required this.id,
    required this.restaurantId,
    required this.restaurantName,
    required this.title,
    required this.category,
    required this.totalQuantity,
    required this.availableQuantity,
    required this.unit,
    required this.preparedAt,
    required this.expiresAt,
    required this.pickupDeadline,
    required this.address,
    required this.city,
    this.reservedQuantity = 0,
    this.deliveredQuantity = 0,
    this.description = '',
    this.storage = '',
    this.allergens = '',
    this.imageUrl,
    this.area = '',
    this.location,
    this.status = DonationStatus.available,
    this.createdAt,
  });

  factory Donation.fromJson(String id, Json j) {
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return Donation(
      id: id,
      restaurantId: j.str('restaurantId'),
      restaurantName: j.str('restaurantName'),
      title: j.str('title'),
      category: j.str('category'),
      description: j.str('description'),
      totalQuantity: j.integer('totalQuantity'),
      availableQuantity: j.integer('availableQuantity'),
      reservedQuantity: j.integer('reservedQuantity'),
      deliveredQuantity: j.integer('deliveredQuantity'),
      unit: j.str('unit'),
      preparedAt: j.date('preparedAt') ?? epoch,
      expiresAt: j.date('expiresAt') ?? epoch,
      pickupDeadline: j.date('pickupDeadline') ?? epoch,
      storage: j.str('storage'),
      allergens: j.str('allergens'),
      imageUrl: j.strOrNull('imageUrl'),
      address: j.str('address'),
      city: j.str('city'),
      area: j.str('area'),
      location: j.point('location'),
      status: enumFromCode(
        DonationStatus.values,
        (v) => v.name,
        j['status'],
        DonationStatus.closed,
      ),
      createdAt: j.date('createdAt'),
    );
  }

  final String id;
  final String restaurantId;
  final String restaurantName;
  final String title;
  final String category;
  final String description;
  final int totalQuantity;
  final int availableQuantity;
  final int reservedQuantity;
  final int deliveredQuantity;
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
  final DonationStatus status;
  final DateTime? createdAt;

  bool isExpired(DateTime now) => !pickupDeadline.isAfter(now);
  bool isRequestable(DateTime now) =>
      status == DonationStatus.available &&
      availableQuantity > 0 &&
      !isExpired(now);

  /// Editing is only safe while nobody holds a reservation.
  bool get isEditable =>
      status == DonationStatus.available &&
      reservedQuantity == 0 &&
      deliveredQuantity == 0;

  bool isActive(DateTime now) => reservedQuantity > 0 || isRequestable(now);
}
