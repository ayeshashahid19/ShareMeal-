import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sharemeal/models/app_user.dart';
import 'package:sharemeal/models/enums.dart';
import 'package:sharemeal/providers/session_provider.dart';
import 'package:sharemeal/screens/restaurant/donation_form_screen.dart';
import 'package:sharemeal/theme/app_theme.dart';

/// A signed-in restaurant, without Firebase.
class _Session extends ChangeNotifier implements SessionProvider {
  @override
  AppUser? user = const AppUser(
    id: 'r1',
    role: UserRole.restaurant,
    name: 'Test',
    email: 'r@example.com',
    address: '1 Main Road',
    city: 'Lahore',
    verificationStatus: VerificationStatus.verified,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _open(WidgetTester t) async {
  t.view.physicalSize = const Size(360, 640);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ChangeNotifierProvider<SessionProvider>(
      create: (_) => _Session(),
      child: MaterialApp(
        theme: AppTheme.light,
        home: const DonationFormScreen(),
      ),
    ),
  );
}

void main() {
  final publish = find.text('Publish donation');

  testWidgets('publish button is visible without scrolling', (t) async {
    await _open(t);
    expect(publish.hitTestable(), findsOneWidget);
    expect(t.getBottomRight(publish).dy, lessThan(640));
  });

  testWidgets('publish button stays above the keyboard', (t) async {
    await _open(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    expect(publish.hitTestable(), findsOneWidget);
    expect(t.getBottomRight(publish).dy, lessThan(640 - 260));
    expect(t.takeException(), isNull);
  });

  testWidgets('publishing an empty form shows the first problem', (t) async {
    await _open(t);
    await t.tap(publish);
    await t.pumpAndSettle();
    expect(find.text('Please correct the highlighted fields.'), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'Food name').hitTestable(),
      findsOneWidget,
    );
  });
}
