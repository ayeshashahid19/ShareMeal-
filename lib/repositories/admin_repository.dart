import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import '../models/enums.dart';
import '../models/json.dart';
import '../models/records.dart';

class PlatformStats {
  const PlatformStats(this.values);
  final Map<String, int> values;
  int operator [](String key) => values[key] ?? 0;
}

/// Certificates, issue reports and platform statistics.
class AdminRepository {
  AdminRepository(this._db);
  final FirebaseFirestore _db;

  CollectionReference<Json> get _certificates => _db.collection('certificates');
  CollectionReference<Json> get _reports => _db.collection('reports');

  // ---------- certificates ----------
  Stream<Certificate?> watchCertificate(
    String volunteerId,
    CertificateKind kind,
  ) => _certificates
      .doc(kind.documentId(volunteerId))
      .snapshots()
      .map((s) => s.exists ? Certificate.fromJson(s.id, s.data()!) : null);

  Stream<List<Certificate>> watchCertificates() => _certificates
      .limit(300)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => Certificate.fromJson(d.id, d.data())).toList()
              ..sort((a, b) => a.status.index.compareTo(b.status.index)),
      );

  Future<void> requestCertificate(AppUser volunteer, CertificateKind kind) =>
      _certificates.doc(kind.documentId(volunteer.id)).set({
        'volunteerId': volunteer.id,
        'volunteerName': volunteer.name,
        'verifiedDeliveries': volunteer.verifiedDeliveries,
        'status': CertificateStatus.pending.name,
        'adminNote': null,
        'certificateNumber': null,
        'reviewedAt': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> reviewCertificate(
    Certificate c, {
    required bool approve,
    String? note,
  }) {
    final year = DateTime.now().year;
    final code = c.volunteerId.length < 8
        ? c.volunteerId
        : c.volunteerId.substring(0, 8);
    final number = 'SM-$year-${code.toUpperCase()}-${c.kind.target}';
    return _certificates.doc(c.kind.documentId(c.volunteerId)).update({
      'status':
          (approve ? CertificateStatus.approved : CertificateStatus.rejected)
              .name,
      'certificateNumber': approve ? number : null,
      'adminNote': note,
      'reviewedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ---------- reports ----------
  Future<void> submitReport({
    required AppUser reporter,
    required String category,
    required String subject,
    required String description,
    String? refId,
  }) => _reports.add({
    'reporterId': reporter.id,
    'reporterName': reporter.displayName,
    'reporterRole': reporter.role.name,
    'category': category,
    'subject': subject,
    'description': description,
    'refId': refId,
    'status': ReportStatus.open.name,
    'adminNote': null,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Stream<List<IssueReport>> watchReports() => _reportList(_reports);

  Stream<List<IssueReport>> watchMyReports(String userId) =>
      _reportList(_reports.where('reporterId', isEqualTo: userId));

  Stream<List<IssueReport>> _reportList(Query<Json> q) => q
      .limit(300)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => IssueReport.fromJson(d.id, d.data())).toList()
              ..sort((a, b) {
                final byStatus = a.status.index.compareTo(b.status.index);
                return byStatus != 0
                    ? byStatus
                    : (b.createdAt ?? DateTime.now()).compareTo(
                        a.createdAt ?? DateTime.now(),
                      );
              }),
      );

  Future<void> updateReport(String id, ReportStatus status, String? note) =>
      _reports.doc(id).update({
        'status': status.name,
        'adminNote': note,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  // ---------- statistics ----------
  Future<PlatformStats> loadStats() async {
    Query<Json> users(UserRole r) =>
        _db.collection('users').where('role', isEqualTo: r.name);
    Query<Json> status(String collection, String value) =>
        _db.collection(collection).where('status', isEqualTo: value);

    final queries = <String, Query<Json>>{
      'restaurants': users(UserRole.restaurant),
      'ngos': users(UserRole.ngo),
      'volunteers': users(UserRole.volunteer),
      'pendingVerifications': _db
          .collection('users')
          .where('verificationStatus', isEqualTo: 'pending'),
      'donations': _db.collection('donations'),
      'availableDonations': status('donations', 'available'),
      'requests': _db.collection('donation_requests'),
      'completedRequests': status('donation_requests', 'completed'),
      'openDeliveries': status('deliveries', 'open'),
      'verifiedDeliveries': status('deliveries', 'verified'),
      'pendingCertificates': status('certificates', 'pending'),
      'openReports': status('reports', 'open'),
    };
    final counts = await Future.wait(
      queries.values.map((q) => q.count().get()),
    );
    return PlatformStats({
      for (final (i, key) in queries.keys.indexed) key: counts[i].count ?? 0,
    });
  }
}
