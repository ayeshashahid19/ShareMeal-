import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart';

import '../models/app_user.dart';
import '../models/enums.dart';
import '../models/json.dart';

/// The editable part of a profile.
class ProfileInput {
  const ProfileInput({
    required this.name,
    required this.phone,
    required this.city,
    required this.area,
    required this.address,
    required this.organizationName,
    required this.registrationNumber,
    required this.description,
    required this.location,
  });

  final String name;
  final String phone;
  final String city;
  final String area;
  final String address;
  final String organizationName;
  final String registrationNumber;
  final String description;
  final LatLng? location;
}

class UserRepository {
  UserRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Json> get _users => _db.collection('users');

  /// Emits null when the account has no profile document yet.
  Stream<AppUser?> watch(String id) => _users
      .doc(id)
      .snapshots()
      // A missing document in the offline cache does not mean "no profile".
      .where((s) => s.exists || !s.metadata.isFromCache)
      .map((s) => s.exists ? AppUser.fromJson(s.id, s.data()!) : null);

  Future<void> create({
    required String id,
    required String email,
    required String name,
    required UserRole role,
  }) => _users.doc(id).set({
    'role': role.name,
    'name': name.trim(),
    'email': email,
    'phone': '',
    'city': '',
    'area': '',
    'address': '',
    'organizationName': '',
    'registrationNumber': '',
    'description': '',
    'location': null,
    'verificationStatus': VerificationStatus.unsubmitted.name,
    'verificationNote': null,
    'verificationDocPath': null,
    'suspended': false,
    'verifiedDeliveries': 0,
    'lastVerifiedDeliveryId': null,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> updateProfile(String id, ProfileInput p) =>
      _users.doc(id).update({
        'name': p.name,
        'phone': p.phone,
        'city': p.city,
        'area': p.area,
        'address': p.address,
        'organizationName': p.organizationName,
        'registrationNumber': p.registrationNumber,
        'description': p.description,
        'location': toGeoPoint(p.location),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> submitVerification(String id, String? documentPath) =>
      _users.doc(id).update({
        'verificationStatus': VerificationStatus.pending.name,
        'verificationDocPath': ?documentPath,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---- admin ----
  Stream<List<AppUser>> watchByRole(UserRole role) => _users
      .where('role', isEqualTo: role.name)
      .limit(300)
      .snapshots()
      .map(_toUsers);

  Stream<List<AppUser>> watchPendingVerification() => _users
      .where('verificationStatus', isEqualTo: VerificationStatus.pending.name)
      .limit(300)
      .snapshots()
      .map(_toUsers);

  Future<void> review(String id, VerificationStatus status, String? note) =>
      _users.doc(id).update({
        'verificationStatus': status.name,
        'verificationNote': note,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> setSuspended(String id, bool suspended) => _users.doc(id).update(
    {'suspended': suspended, 'updatedAt': FieldValue.serverTimestamp()},
  );

  List<AppUser> _toUsers(QuerySnapshot<Json> s) =>
      s.docs.map((d) => AppUser.fromJson(d.id, d.data())).toList()..sort(
        (a, b) =>
            a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase()),
      );
}
