import 'package:flutter_test/flutter_test.dart';
import 'package:sharemeal/utils/formatters.dart';
import 'package:sharemeal/utils/validators.dart';

void main() {
  group('sign-in and registration', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('name@site'), isNotNull);
      expect(Validators.email('a b@site.com'), isNotNull);
      expect(Validators.email(' name@site.com '), isNull);
    });
    test('password needs length, letters and numbers', () {
      expect(Validators.password('abc123'), isNotNull);
      expect(Validators.password('abcdefgh'), isNotNull);
      expect(Validators.password('12345678'), isNotNull);
      expect(Validators.password('abcd1234'), isNull);
    });
    test('phone', () {
      expect(Validators.phone('123'), isNotNull);
      expect(Validators.phone('phone number'), isNotNull);
      expect(Validators.phone('+92 300 1234567'), isNull);
    });
  });

  group('donation form', () {
    test('quantity', () {
      for (final bad in ['', 'ten', '1.5', '0', '-4', '11']) {
        expect(Validators.quantity(bad, max: 10), isNotNull, reason: bad);
      }
      expect(Validators.quantity('10', max: 10), isNull);
    });
    test('text length ignores surrounding spaces', () {
      final name = Validators.length('Food name', min: 3, max: 5);
      expect(name('   '), contains('required'));
      expect(name(' ab '), isNotNull);
      expect(name('abcdef'), isNotNull);
      expect(name('abcd'), isNull);
    });

    final now = DateTime(2026, 1, 1, 12);
    String? check(int prepared, int deadline, int expires) =>
        Validators.donationTimes(
          prepared: now.add(Duration(hours: prepared)),
          deadline: now.add(Duration(hours: deadline)),
          expires: now.add(Duration(hours: expires)),
          now: now,
        );
    test('times must be in a sensible order', () {
      expect(check(-1, 4, 6), isNull);
      expect(check(1, 4, 6), contains('future'));
      expect(check(-1, 0, 6), contains('deadline'));
      expect(check(-1, 7, 6), contains('before the food expires'));
      expect(check(-1, 2, -2), contains('Expiry'));
    });
  });

  test('formatting', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(titleCase('  lahore   CANTT '), 'Lahore Cantt');
    expect(titleCase(''), '');
    expect(formatKm(0.42), '420 m');
    expect(formatKm(3.14), '3.1 km');
    expect(timeLeft(now, now), 'ended');
    expect(
      timeLeft(now.add(const Duration(minutes: 200)), now),
      'in 3 h 20 min',
    );
  });
}
