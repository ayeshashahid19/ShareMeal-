import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'config/firebase_bootstrap.dart';
import 'screens/general/start_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    if (!await startFirebase()) {
      runApp(const SetupRequiredApp());
      return;
    }
  } catch (e) {
    debugPrint('Firebase could not start: $e');
    runApp(SetupRequiredApp(error: 'Check your Firebase settings. ($e)'));
    return;
  }
  runApp(ShareMealApp(prefs: await SharedPreferences.getInstance()));
}
