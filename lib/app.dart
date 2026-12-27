import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/app_config.dart';
import 'providers/session_provider.dart';
import 'repositories/admin_repository.dart';
import 'repositories/auth_repository.dart';
import 'repositories/donation_repository.dart';
import 'repositories/notification_repository.dart';
import 'repositories/user_repository.dart';
import 'repositories/workflow_repository.dart';
import 'routing/app_router.dart';
import 'screens/volunteer/declined_tasks.dart';
import 'services/image_service.dart';
import 'services/location_service.dart';
import 'services/push_service.dart';
import 'theme/app_theme.dart';

/// Creates the repositories once and makes them available to every screen.
class ShareMealApp extends StatefulWidget {
  const ShareMealApp({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  State<ShareMealApp> createState() => _ShareMealAppState();
}

class _ShareMealAppState extends State<ShareMealApp> {
  final _db = FirebaseFirestore.instance;
  late final _users = UserRepository(_db);
  late final _notifications = NotificationRepository(
    _db,
    FirebaseAuth.instance,
  );
  late final _session = SessionProvider(
    AuthRepository(FirebaseAuth.instance),
    _users,
    PushService(_db),
    widget.prefs,
  );
  late final GoRouter _router = createRouter(_session);

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _session),
      ChangeNotifierProvider(create: (_) => DeclinedTasks(widget.prefs)),
      Provider.value(value: _users),
      Provider.value(value: _notifications),
      Provider(create: (_) => DonationRepository(_db)),
      Provider(create: (_) => WorkflowRepository(_db, _notifications)),
      Provider(create: (_) => AdminRepository(_db)),
      Provider(create: (_) => ImageService(FirebaseStorage.instance)),
      Provider(create: (_) => LocationService()),
    ],
    child: MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router,
    ),
  );
}
