import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sharemeal/domain/workflow.dart';
import 'package:sharemeal/models/enums.dart';
import 'package:sharemeal/screens/general/auth_screens.dart';
import 'package:sharemeal/screens/general/start_screens.dart';
import 'package:sharemeal/theme/app_theme.dart';
import 'package:sharemeal/widgets/common.dart';

Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('AsyncButton ignores repeated taps', (tester) async {
    final done = Completer<void>();
    var calls = 0;
    await show(
      tester,
      AsyncButton(
        label: 'Send',
        onPressed: () {
          calls++;
          return done.future;
        },
      ),
    );
    await tester.tap(find.byType(AsyncButton));
    await tester.pump();
    await tester.tap(find.byType(AsyncButton), warnIfMissed: false);
    await tester.pump();
    expect(calls, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    done.complete();
    await tester.pumpAndSettle();
    expect(find.text('Send'), findsOneWidget);
  });

  testWidgets('AsyncButton shows the reason when an action fails', (t) async {
    await show(
      t,
      AsyncButton(
        label: 'Approve',
        onPressed: () async => throw const WorkflowException('Only 3 left.'),
      ),
    );
    await t.tap(find.text('Approve'));
    await t.pump();
    expect(find.text('Only 3 left.'), findsOneWidget);
  });

  testWidgets('LiveView shows loading, empty, data and error', (t) async {
    final c = StreamController<List<int>>();
    addTearDown(c.close);
    await show(
      t,
      LiveView<List<int>>(
        stream: () => c.stream,
        isEmpty: (l) => l.isEmpty,
        empty: const Text('none'),
        builder: (_, l) => Text('items ${l.length}'),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    c.add([]);
    await t.pump();
    await t.pump();
    expect(find.text('none'), findsOneWidget);
    c.add([1, 2]);
    await t.pump();
    await t.pump();
    expect(find.text('items 2'), findsOneWidget);
    c.addError(Exception('x'));
    await t.pump();
    await t.pump();
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('sign-in form explains missing fields', (t) async {
    await t.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );
    await t.tap(find.text('Sign in'));
    await t.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);
  });

  testWidgets('role selector offers three roles, never admin', (t) async {
    UserRole? chosen;
    await show(
      t,
      SingleChildScrollView(
        child: RoleSelector(value: null, onChanged: (r) => chosen = r),
      ),
    );
    expect(find.text('Admin'), findsNothing);
    await t.tap(find.text('NGO'));
    expect(chosen, UserRole.ngo);
  });

  testWidgets('says so when Firebase is not configured', (t) async {
    await t.pumpWidget(const SetupRequiredApp());
    expect(find.text('Firebase setup required'), findsOneWidget);
  });

  testWidgets('small phone with large text does not overflow', (t) async {
    t.view.physicalSize = const Size(320, 560);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await t.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
    );
    expect(t.takeException(), isNull);
    await show(
      t,
      const PageBody(
        children: [
          StatGrid([
            Stat('Certificates to review', '12', Icons.star),
            Stat('Waiting for volunteer', '3', Icons.star),
          ]),
          SectionTitle('A fairly long section title', actionLabel: 'See all'),
        ],
      ),
    );
    expect(t.takeException(), isNull);
  });
}
