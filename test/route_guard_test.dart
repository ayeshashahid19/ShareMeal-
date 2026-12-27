import 'package:flutter_test/flutter_test.dart';
import 'package:sharemeal/models/app_user.dart';
import 'package:sharemeal/models/enums.dart';
import 'package:sharemeal/providers/session_provider.dart';
import 'package:sharemeal/routing/route_guard.dart';

String? go(
  String location, {
  SessionStatus status = SessionStatus.ready,
  UserRole? role,
  bool seen = true,
}) => guardRoute(
  status: status,
  role: role,
  onboardingSeen: seen,
  location: location,
);

void main() {
  test('each role is kept out of every other role area', () {
    for (final role in UserRole.values) {
      for (final area in UserRole.values) {
        expect(
          go('/${area.name}', role: role),
          area == role ? isNull : '/${role.name}',
        );
      }
    }
  });
  test('nested admin pages are protected too', () {
    expect(go('/admin/users/abc', role: UserRole.volunteer), '/volunteer');
    expect(go('/admin/users/abc', role: UserRole.admin), isNull);
  });
  test('signed-out users only see public pages', () {
    const out = SessionStatus.signedOut;
    expect(go('/admin', status: out), '/login');
    expect(go('/donation/1', status: out), '/login');
    expect(go('/register', status: out), isNull);
    expect(go('/login', status: out, seen: false), '/onboarding');
  });
  test('suspended and unfinished accounts are held', () {
    expect(go('/ngo', status: SessionStatus.suspended), '/suspended');
    expect(go('/ngo', status: SessionStatus.needsProfile), '/complete-profile');
    expect(go('/ngo', status: SessionStatus.loading), '/splash');
  });
  test('after sign-in the user goes to their own home', () {
    expect(go('/login', role: UserRole.ngo), '/ngo');
    expect(go('/settings', role: UserRole.ngo), isNull);
  });
  test('admin cannot be chosen at registration', () {
    expect(UserRole.selectable, isNot(contains(UserRole.admin)));
  });
  test('an unknown role never becomes admin', () {
    expect(AppUser.fromJson('x', {'role': 'root'}).role, UserRole.volunteer);
    expect(AppUser.fromJson('x', {}).role, UserRole.volunteer);
  });
}
