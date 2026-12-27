import 'package:latlong2/latlong.dart';

import 'enums.dart';
import 'json.dart';

/// A volunteer task. Its ID equals the donation request's ID.
class Delivery {
  const Delivery({
    required this.id,
    required this.donationId,
    required this.donationTitle,
    required this.quantity,
    required this.unit,
    required this.restaurantId,
    required this.restaurantName,
    required this.pickupAddress,
    required this.ngoId,
    required this.ngoName,
    required this.dropAddress,
    required this.pickupDeadline,
    this.pickupLocation,
    this.dropLocation,
    this.city = '',
    this.volunteerId,
    this.volunteerName,
    this.status = DeliveryStatus.open,
    this.proofNote,
    this.proofImageUrl,
    this.createdAt,
    this.acceptedAt,
    this.pickedUpAt,
    this.deliveredAt,
    this.verifiedAt,
  });

  factory Delivery.fromJson(String id, Json j) => Delivery(
    id: id,
    donationId: j.str('donationId'),
    donationTitle: j.str('donationTitle'),
    quantity: j.integer('quantity'),
    unit: j.str('unit'),
    restaurantId: j.str('restaurantId'),
    restaurantName: j.str('restaurantName'),
    pickupAddress: j.str('pickupAddress'),
    pickupLocation: j.point('pickupLocation'),
    ngoId: j.str('ngoId'),
    ngoName: j.str('ngoName'),
    dropAddress: j.str('dropAddress'),
    dropLocation: j.point('dropLocation'),
    city: j.str('city'),
    pickupDeadline:
        j.date('pickupDeadline') ?? DateTime.fromMillisecondsSinceEpoch(0),
    volunteerId: j.strOrNull('volunteerId'),
    volunteerName: j.strOrNull('volunteerName'),
    status: enumFromCode(
      DeliveryStatus.values,
      (v) => v.code,
      j['status'],
      DeliveryStatus.cancelled,
    ),
    proofNote: j.strOrNull('proofNote'),
    proofImageUrl: j.strOrNull('proofImageUrl'),
    createdAt: j.date('createdAt'),
    acceptedAt: j.date('acceptedAt'),
    pickedUpAt: j.date('pickedUpAt'),
    deliveredAt: j.date('deliveredAt'),
    verifiedAt: j.date('verifiedAt'),
  );

  final String id;
  final String donationId;
  final String donationTitle;
  final int quantity;
  final String unit;
  final String restaurantId;
  final String restaurantName;
  final String pickupAddress;
  final LatLng? pickupLocation;
  final String ngoId;
  final String ngoName;
  final String dropAddress;
  final LatLng? dropLocation;
  final String city;
  final DateTime pickupDeadline;
  final String? volunteerId;
  final String? volunteerName;
  final DeliveryStatus status;
  final String? proofNote;
  final String? proofImageUrl;
  final DateTime? createdAt;
  final DateTime? acceptedAt;
  final DateTime? pickedUpAt;
  final DateTime? deliveredAt;
  final DateTime? verifiedAt;
}
