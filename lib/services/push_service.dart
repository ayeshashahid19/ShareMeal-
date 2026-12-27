import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';

/// Registers this device for push notifications.
///
/// Messages are sent by the optional Cloud Function `pushNotification`. The
/// in-app notification list works without any of this.
class PushService {
  PushService(this._db);
  final FirebaseFirestore _db;
  StreamSubscription<String>? _registered;
  DocumentReference<Map<String, dynamic>>? _saved;

  Future<void> register(String userId) async {
    if (AppConfig.useEmulators) return; // FCM has no local emulator.
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      await _registered?.cancel();
      // Listen first: registering reports this device's ID on the stream.
      _registered = messaging.onRegistered.listen((id) => _save(userId, id));
      await messaging.register();
    } catch (e) {
      debugPrint('Push notifications are unavailable: $e');
    }
  }

  /// Call before signing out, so the next user of this phone gets no messages
  /// meant for this one.
  Future<void> unregister() async {
    await _registered?.cancel();
    _registered = null;
    try {
      final saved = _saved;
      if (saved == null) return;
      await saved.delete().timeout(const Duration(seconds: 5));
      await FirebaseMessaging.instance.unregister();
    } catch (e) {
      debugPrint('Push registration was not removed: $e');
    } finally {
      _saved = null;
    }
  }

  Future<void> _save(String userId, String deviceId) async {
    _saved = _db.doc('users/$userId/devices/$deviceId');
    await _saved!.set({'updatedAt': FieldValue.serverTimestamp()});
  }
}
