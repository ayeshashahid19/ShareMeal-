import 'package:latlong2/latlong.dart';

import 'enums.dart';
import 'json.dart';

class DonationRequest {
  const DonationRequest({
    required this.id,
    required this.donationId,
    required this.donationTitle,
    required this.restaurantId,
    required this.restaurantName,
    required this.ngoId,
    required this.ngoName,
    required this.quantity,
    required this.unit,
    required this.pickupAddress,
    required this.pickupDeadline,
    this.note = '',
    this.status = RequestStatus.pending,
    this.scheduledAt,
    this.pickupLocation,
    this.ngoAddress = '',
    this.ngoLocation,
    this.city = '',
    this.rejectReason,
    this.createdAt,
    this.completedAt,
  });

  factory DonationRequest.fromJson(String id, Json j) => DonationRequest(
    id: id,
    donationId: j.str('donationId'),
    donationTitle: j.str('donationTitle'),
    restaurantId: j.str('restaurantId'),
    restaurantName: j.str('restaurantName'),
    ngoId: j.str('ngoId'),
    ngoName: j.str('ngoName'),
    quantity: j.integer('quantity'),
    unit: j.str('unit'),
    note: j.str('note'),
    status: enumFromCode(
      RequestStatus.values,
      (v) => v.name,
      j['status'],
      RequestStatus.cancelled,
    ),
    scheduledAt: j.date('scheduledAt'),
    pickupAddress: j.str('pickupAddress'),
    pickupLocation: j.point('pickupLocation'),
    pickupDeadline:
        j.date('pickupDeadline') ?? DateTime.fromMillisecondsSinceEpoch(0),
    ngoAddress: j.str('ngoAddress'),
    ngoLocation: j.point('ngoLocation'),
    city: j.str('city'),
    rejectReason: j.strOrNull('rejectReason'),
    createdAt: j.date('createdAt'),
    completedAt: j.date('completedAt'),
  );

  /// One fixed ID per NGO and donation makes duplicate requests impossible.
  static String idFor(String donationId, String ngoId) =>
      '${donationId}_$ngoId';

  final String id;
  final String donationId;
  final String donationTitle;
  final String restaurantId;
  final String restaurantName;
  final String ngoId;
  final String ngoName;
  final int quantity;
  final String unit;
  final String note;
  final RequestStatus status;
  final DateTime? scheduledAt;
  final String pickupAddress;
  final LatLng? pickupLocation;
  final DateTime pickupDeadline;
  final String ngoAddress;
  final LatLng? ngoLocation;
  final String city;
  final String? rejectReason;
  final DateTime? createdAt;
  final DateTime? completedAt;
}
