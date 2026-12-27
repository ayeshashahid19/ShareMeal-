import 'package:latlong2/latlong.dart';

import 'enums.dart';
import 'json.dart';

class AppUser {
  const AppUser({
    required this.id,
    required this.role,
    required this.name,
    required this.email,
    this.phone = '',
    this.city = '',
    this.area = '',
    this.address = '',
    this.organizationName = '',
    this.registrationNumber = '',
    this.description = '',
    this.location,
    this.verificationStatus = VerificationStatus.unsubmitted,
    this.verificationNote,
    this.verificationDocPath,
    this.suspended = false,
    this.verifiedDeliveries = 0,
    this.createdAt,
  });

  factory AppUser.fromJson(String id, Json j) => AppUser(
    id: id,
    // Unknown roles get the least privileged one.
    role: UserRole.parse(j['role']) ?? UserRole.volunteer,
    name: j.str('name'),
    email: j.str('email'),
    phone: j.str('phone'),
    city: j.str('city'),
    area: j.str('area'),
    address: j.str('address'),
    organizationName: j.str('organizationName'),
    registrationNumber: j.str('registrationNumber'),
    description: j.str('description'),
    location: j.point('location'),
    verificationStatus: enumFromCode(
      VerificationStatus.values,
      (v) => v.name,
      j['verificationStatus'],
      VerificationStatus.unsubmitted,
    ),
    verificationNote: j.strOrNull('verificationNote'),
    verificationDocPath: j.strOrNull('verificationDocPath'),
    suspended: j['suspended'] == true,
    verifiedDeliveries: j.integer('verifiedDeliveries'),
    createdAt: j.date('createdAt'),
  );

  final String id;
  final UserRole role;
  final String name;
  final String email;
  final String phone;
  final String city;
  final String area;
  final String address;
  final String organizationName;
  final String registrationNumber;
  final String description;
  final LatLng? location;
  final VerificationStatus verificationStatus;
  final String? verificationNote;
  final String? verificationDocPath;
  final bool suspended;
  final int verifiedDeliveries;
  final DateTime? createdAt;

  bool get isVerified => verificationStatus == VerificationStatus.verified;
  bool get isOrganization =>
      role == UserRole.restaurant || role == UserRole.ngo;
  String get displayName =>
      organizationName.isNotEmpty ? organizationName : name;

  /// Details an organisation needs before it can be reviewed.
  bool get isProfileComplete =>
      phone.isNotEmpty &&
      city.isNotEmpty &&
      address.isNotEmpty &&
      (!isOrganization ||
          (organizationName.isNotEmpty && registrationNumber.isNotEmpty));
}
