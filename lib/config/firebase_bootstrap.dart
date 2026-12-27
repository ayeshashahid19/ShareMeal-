import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../firebase_options.dart';
import 'app_config.dart';

/// Options for the local emulators only. "demo-" projects never contact
/// Google's servers and these values are not credentials.
const _emulatorOptions = FirebaseOptions(
  apiKey: 'demo-key-for-local-emulators',
  appId: '1:000000000000:android:0000000000000000',
  messagingSenderId: '000000000000',
  projectId: 'demo-sharemeal',
  storageBucket: 'demo-sharemeal.appspot.com',
);

/// Starts Firebase. Returns false when no project has been configured.
Future<bool> startFirebase() async {
  if (AppConfig.useEmulators) {
    await Firebase.initializeApp(options: _emulatorOptions);
    const host = AppConfig.emulatorHost;
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
    await FirebaseAuth.instance.useAuthEmulator(host, 9099);
    await FirebaseStorage.instance.useStorageEmulator(host, 9199);
    await _dropForgottenSession();
    return true;
  }
  final FirebaseOptions options;
  try {
    options = DefaultFirebaseOptions.currentPlatform;
  } on UnsupportedError {
    return false;
  }
  await Firebase.initializeApp(options: options);
  return true;
}

/// The emulators forget their accounts when they stop. A session from an
/// earlier run would then leave the app waiting on the splash screen.
Future<void> _dropForgottenSession() async {
  final auth = FirebaseAuth.instance;
  try {
    await auth.currentUser?.reload();
  } on FirebaseAuthException catch (e) {
    if (e.code != 'network-request-failed') await auth.signOut();
  }
}
