/// Status values. `code` is what Firestore stores and what firestore.rules
/// checks; `label` is what people see.
library;

import '../config/app_config.dart';

T enumFromCode<T extends Enum>(
  List<T> values,
  String Function(T) code,
  Object? raw,
  T fallback,
) {
  for (final v in values) {
    if (code(v) == raw) return v;
  }
  return fallback;
}

enum UserRole {
  restaurant('Restaurant', 'Share surplus food with people who need it'),
  ngo('NGO', 'Receive food and distribute it in your community'),
  volunteer('Volunteer', 'Carry donations from restaurants to NGOs'),
  admin('Admin', 'Manage the ShareMeal platform');

  const UserRole(this.label, this.description);
  final String label;
  final String description;

  /// Roles a person may choose when registering. Admin is never one of them.
  static const selectable = [restaurant, ngo, volunteer];

  static UserRole? parse(Object? raw) {
    for (final r in values) {
      if (r.name == raw) return r;
    }
    return null;
  }
}

enum VerificationStatus {
  unsubmitted('Not submitted'),
  pending('Under review'),
  verified('Verified'),
  rejected('Rejected');

  const VerificationStatus(this.label);
  final String label;
}

enum DonationStatus {
  available('Available'),
  reserved('Fully reserved'),
  closed('Closed'),
  completed('Completed');

  const DonationStatus(this.label);
  final String label;
}

enum RequestStatus {
  pending('Waiting for approval'),
  approved('Approved'),
  rejected('Rejected'),
  scheduled('Pickup scheduled'),
  delivery('Volunteer delivery'),
  completed('Received'),
  cancelled('Cancelled');

  const RequestStatus(this.label);
  final String label;

  bool get isFinal =>
      this == rejected || this == completed || this == cancelled;
}

enum DeliveryStatus {
  open('open', 'Waiting for a volunteer'),
  accepted('accepted', 'Volunteer assigned'),
  pickedUp('picked_up', 'On the way'),
  delivered('delivered', 'Delivered, awaiting confirmation'),
  verified('verified', 'Verified by NGO'),
  cancelled('cancelled', 'Cancelled');

  const DeliveryStatus(this.code, this.label);
  final String code;
  final String label;

  bool get isActive =>
      this == accepted || this == pickedUp || this == delivered;
}

/// The certificates a volunteer can earn. Each one is a separate document, so
/// each can be requested and approved once.
enum CertificateKind {
  firstDelivery(1, 'First delivery certificate', '_first'),
  fiftyDeliveries(
    AppConfig.certificateTarget,
    '${AppConfig.certificateTarget} deliveries certificate',
    '',
  );

  const CertificateKind(this.target, this.label, this._suffix);

  /// Verified deliveries needed. Also enforced in firestore.rules.
  final int target;
  final String label;
  final String _suffix;

  String documentId(String volunteerId) => '$volunteerId$_suffix';

  static CertificateKind fromDocumentId(String id) =>
      id.endsWith(firstDelivery._suffix) ? firstDelivery : fiftyDeliveries;
}

enum CertificateStatus {
  pending('Under review'),
  approved('Approved'),
  rejected('Not approved');

  const CertificateStatus(this.label);
  final String label;
}

enum ReportStatus {
  open('Open'),
  reviewing('In review'),
  resolved('Resolved');

  const ReportStatus(this.label);
  final String label;
}

const foodCategories = [
  'Cooked meals',
  'Bakery',
  'Fruit & vegetables',
  'Dairy',
  'Packaged food',
  'Drinks',
  'Other',
];

const quantityUnits = ['meals', 'kg', 'packs', 'pieces', 'litres'];
