import 'enums.dart';
import 'json.dart';

class Certificate {
  const Certificate({
    required this.kind,
    required this.volunteerId,
    required this.volunteerName,
    required this.verifiedDeliveries,
    required this.status,
    this.certificateNumber,
    this.adminNote,
    this.createdAt,
    this.reviewedAt,
  });

  factory Certificate.fromJson(String id, Json j) => Certificate(
    kind: CertificateKind.fromDocumentId(id),
    volunteerId: j.str('volunteerId'),
    volunteerName: j.str('volunteerName'),
    verifiedDeliveries: j.integer('verifiedDeliveries'),
    status: enumFromCode(
      CertificateStatus.values,
      (v) => v.name,
      j['status'],
      CertificateStatus.pending,
    ),
    certificateNumber: j.strOrNull('certificateNumber'),
    adminNote: j.strOrNull('adminNote'),
    createdAt: j.date('createdAt'),
    reviewedAt: j.date('reviewedAt'),
  );

  final CertificateKind kind;
  final String volunteerId;
  final String volunteerName;
  final int verifiedDeliveries;
  final CertificateStatus status;
  final String? certificateNumber;
  final String? adminNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
    this.refId,
    this.createdAt,
  });

  factory AppNotification.fromJson(String id, Json j) => AppNotification(
    id: id,
    type: j.str('type'),
    title: j.str('title'),
    body: j.str('body'),
    read: j['read'] == true,
    refId: j.strOrNull('refId'),
    createdAt: j.date('createdAt'),
  );

  final String id;
  final String type;
  final String title;
  final String body;
  final bool read;
  final String? refId;
  final DateTime? createdAt;
}

class IssueReport {
  const IssueReport({
    required this.id,
    required this.reporterName,
    required this.reporterRole,
    required this.category,
    required this.subject,
    required this.description,
    required this.status,
    this.refId,
    this.adminNote,
    this.createdAt,
  });

  factory IssueReport.fromJson(String id, Json j) => IssueReport(
    id: id,
    reporterName: j.str('reporterName'),
    reporterRole: j.str('reporterRole'),
    category: j.str('category'),
    subject: j.str('subject'),
    description: j.str('description'),
    refId: j.strOrNull('refId'),
    adminNote: j.strOrNull('adminNote'),
    status: enumFromCode(
      ReportStatus.values,
      (v) => v.name,
      j['status'],
      ReportStatus.open,
    ),
    createdAt: j.date('createdAt'),
  );

  final String id;
  final String reporterName;
  final String reporterRole;
  final String category;
  final String subject;
  final String description;
  final ReportStatus status;
  final String? refId;
  final String? adminNote;
  final DateTime? createdAt;
}
