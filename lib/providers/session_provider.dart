import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_user.dart';
import '../models/enums.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';
import '../services/push_service.dart';

enum SessionStatus {
  loading,
  signedOut,
  needsProfile,
  suspended,
  ready,
  failed,
}

/// Who is signed in. The role always comes from the server's user document,
/// never from local storage, so it cannot be changed on the device.
class SessionProvider extends ChangeNotifier {
  SessionProvider(this._auth, this._users, this._push, this._prefs) {
    _authSub = _auth.changes.listen(_onAuthChanged);
  }

  final AuthRepository _auth;
  final UserRepository _users;
  final PushService _push;
  final SharedPreferences _prefs;
  late final StreamSubscription<User?> _authSub;
  StreamSubscription<AppUser?>? _userSub;
  bool _registering = false;
  bool _pushRegistered = false;

  SessionStatus status = SessionStatus.loading;
  AppUser? user;

  bool get onboardingSeen => _prefs.getBool('onboarding_seen') ?? false;

  Future<void> finishOnboarding() async {
    await _prefs.setBool('onboarding_seen', true);
    notifyListeners();
  }

  Future<void> signIn(String email, String password) =>
      _auth.signIn(email, password);

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    _registering = true;
    try {
      await _auth.register(email, password);
      await createProfile(name: name, role: role);
    } finally {
      // If only the profile failed, the user lands on "Complete profile".
      _registering = false;
      if (_auth.current != null && user == null) {
        _listenToProfile(_auth.current!.uid);
      }
    }
  }

  Future<void> createProfile({required String name, required UserRole role}) {
    final account = _auth.current!;
    return _users.create(
      id: account.uid,
      email: account.email!,
      name: name,
      role: role,
    );
  }

  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordReset(email);

  Future<void> signOut() async {
    await _push.unregister();
    await _auth.signOut();
  }

  void retry() {
    final account = _auth.current;
    if (account != null) _listenToProfile(account.uid);
  }

  void _onAuthChanged(User? account) {
    if (account == null) {
      _userSub?.cancel();
      _userSub = null;
      _pushRegistered = false;
      user = null;
      _set(SessionStatus.signedOut);
    } else if (!_registering) {
      _listenToProfile(account.uid);
    }
  }

  void _listenToProfile(String id) {
    _userSub?.cancel();
    _set(SessionStatus.loading);
    _userSub = _users
        .watch(id)
        .listen(
          (u) {
            user = u;
            if (u == null) {
              _set(SessionStatus.needsProfile);
            } else if (u.suspended) {
              _set(SessionStatus.suspended);
            } else {
              _set(SessionStatus.ready);
              if (!_pushRegistered) {
                _pushRegistered = true;
                unawaited(_push.register(u.id));
              }
            }
          },
          onError: (Object e) {
            debugPrint('Profile could not be loaded: $e');
            _set(SessionStatus.failed);
          },
        );
  }

  void _set(SessionStatus s) {
    status = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub.cancel();
    _userSub?.cancel();
    super.dispose();
  }
}
