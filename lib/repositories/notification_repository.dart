import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/json.dart';
import '../models/records.dart';

class NotificationRepository {
  NotificationRepository(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Json> get _col => _db.collection('notifications');

  Stream<List<AppNotification>> watch(String userId) => _col
      .where('userId', isEqualTo: userId)
      .limit(100)
      .snapshots()
      .map(
        (s) =>
            s.docs.map((d) => AppNotification.fromJson(d.id, d.data())).toList()
              ..sort(
                (a, b) => (b.createdAt ?? DateTime.now()).compareTo(
                  a.createdAt ?? DateTime.now(),
                ),
              ),
      );

  /// Best effort: the action it describes has already been saved, so a failed
  /// notification must not be reported as a failed action.
  Future<void> send({
    required String to,
    required String type,
    required String title,
    required String body,
    String? refId,
    String? id,
  }) async {
    try {
      final doc = id == null ? _col.doc() : _col.doc(id);
      await doc
          .set({
            'userId': to,
            'type': type,
            'title': title,
            'body': body.length > 300 ? '${body.substring(0, 297)}...' : body,
            'refId': refId,
            'read': false,
            'createdBy': _auth.currentUser!.uid,
            'createdAt': FieldValue.serverTimestamp(),
          })
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      debugPrint('Notification "$type" was not sent: $e');
    }
  }

  /// Tells a volunteer once that they earned a certificate.
  Future<void> certificateEligible(
    String volunteerId,
    CertificateKind kind,
  ) async {
    final id = 'cert_${kind.documentId(volunteerId)}';
    try {
      if ((await _col.doc(id).get()).exists) return;
    } catch (_) {
      return;
    }
    await send(
      id: id,
      to: volunteerId,
      type: 'certificate_eligible',
      title: 'You earned a certificate',
      body: switch (kind) {
        CertificateKind.firstDelivery => 'You completed your first verified delivery. Request your certificate now.',
        CertificateKind.fiftyDeliveries =>
          'You reached ${kind.target} verified deliveries. Request your certificate now.',
      },
    );
  }

  Future<void> markRead(String id) => _col.doc(id).update({'read': true});

  Future<void> markAllRead(Iterable<AppNotification> items) async {
    final batch = _db.batch();
    for (final n in items.where((n) => !n.read)) {
      batch.update(_col.doc(n.id), {'read': true});
    }
    await batch.commit();
  }
}
