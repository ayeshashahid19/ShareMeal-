import '../models/enums.dart';
import '../providers/session_provider.dart';

/// Decides where a user may go. Pure function, so it is easy to test.
///
/// This only controls what is displayed. Even if it were bypassed, the server
/// would refuse the data, because firestore.rules checks the role again.
String? guardRoute({
  required SessionStatus status,
  required UserRole? role,
  required bool onboardingSeen,
  required String location,
}) {
  const public = {'/login', '/register', '/forgot-password'};

  String? goTo(String target) => location == target ? null : target;

  switch (status) {
    case SessionStatus.loading:
    case SessionStatus.failed:
      return goTo('/splash');
    case SessionStatus.signedOut:
      if (!onboardingSeen) return goTo('/onboarding');
      return public.contains(location) ? null : '/login';
    case SessionStatus.needsProfile:
      return goTo('/complete-profile');
    case SessionStatus.suspended:
      return goTo('/suspended');
    case SessionStatus.ready:
      final home = '/${role!.name}';
      const entry = {
        '/',
        '/splash',
        '/onboarding',
        '/complete-profile',
        '/suspended',
        ...public,
      };
      if (entry.contains(location)) return home;
      // Role areas: /restaurant..., /ngo..., /volunteer..., /admin...
      final area = location.split('/')[1];
      final owner = UserRole.parse(area);
      return owner != null && owner != role ? home : null;
  }
}
