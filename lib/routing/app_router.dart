import 'package:go_router/go_router.dart';

import '../providers/session_provider.dart';
import '../screens/admin/admin_home.dart';
import '../screens/general/account_screens.dart';
import '../screens/general/auth_screens.dart';
import '../screens/general/info_screens.dart';
import '../screens/general/start_screens.dart';
import '../screens/ngo/ngo_home.dart';
import '../screens/restaurant/donation_form_screen.dart';
import '../screens/restaurant/restaurant_home.dart';
import '../screens/shared/delivery_details_screen.dart';
import '../screens/shared/donation_details_screen.dart';
import '../screens/shared/request_details_screen.dart';
import '../screens/volunteer/volunteer_home.dart';
import 'route_guard.dart';

GoRouter createRouter(SessionProvider session) => GoRouter(
  initialLocation: '/splash',
  refreshListenable: session,
  redirect: (context, state) => guardRoute(
    status: session.status,
    role: session.user?.role,
    onboardingSeen: session.onboardingSeen,
    location: state.matchedLocation,
  ),
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (_, _) => const OnboardingScreen()),
    GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
    GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
    GoRoute(
      path: '/forgot-password',
      builder: (_, _) => const ForgotPasswordScreen(),
    ),
    GoRoute(
      path: '/complete-profile',
      builder: (_, _) => const CompleteProfileScreen(),
    ),
    GoRoute(path: '/suspended', builder: (_, _) => const SuspendedScreen()),

    // One protected area per role.
    GoRoute(path: '/restaurant', builder: (_, _) => const RestaurantHome()),
    GoRoute(
      path: '/restaurant/donations/new',
      builder: (_, _) => const DonationFormScreen(),
    ),
    GoRoute(
      path: '/restaurant/donations/:id/edit',
      builder: (_, s) => EditDonationScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(path: '/ngo', builder: (_, _) => const NgoHome()),
    GoRoute(path: '/volunteer', builder: (_, _) => const VolunteerHome()),
    GoRoute(
      path: '/volunteer/certificate',
      builder: (_, _) => const CertificateScreen(),
    ),
    GoRoute(path: '/admin', builder: (_, _) => const AdminHome()),
    GoRoute(
      path: '/admin/users/:id',
      builder: (_, s) => AdminUserScreen(id: s.pathParameters['id']!),
    ),

    // Shared by signed-in users; the server decides what each may read.
    GoRoute(
      path: '/donation/:id',
      builder: (_, s) => DonationDetailsScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/request/:id',
      builder: (_, s) => RequestDetailsScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/delivery/:id',
      builder: (_, s) => DeliveryDetailsScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/profile/edit',
      builder: (_, _) => const EditProfileScreen(),
    ),
    GoRoute(
      path: '/verification',
      builder: (_, _) => const VerificationScreen(),
    ),
    GoRoute(
      path: '/notifications',
      builder: (_, _) => const NotificationsScreen(),
    ),
    GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
    GoRoute(path: '/help', builder: (_, _) => const HelpScreen()),
    GoRoute(
      path: '/report',
      builder: (_, s) => ReportScreen(refId: s.uri.queryParameters['ref']),
    ),
    GoRoute(path: '/about', builder: (_, _) => const AboutScreen()),
  ],
);
