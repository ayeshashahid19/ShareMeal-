import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sharemeal/models/app_user.dart';
import 'package:sharemeal/models/enums.dart';
import 'package:sharemeal/models/records.dart';
import 'package:sharemeal/repositories/admin_repository.dart';
import 'package:sharemeal/screens/volunteer/volunteer_home.dart';
import 'package:sharemeal/theme/app_theme.dart';

class _Repo extends Fake implements AdminRepository {
  _Repo([this.saved]);
  final Certificate? saved;
  final requested = <CertificateKind>[];

  @override
  Stream<Certificate?> watchCertificate(String id, CertificateKind kind) =>
      Stream.value(saved?.kind == kind ? saved : null);

  @override
  Future<void> requestCertificate(AppUser v, CertificateKind kind) async =>
      requested.add(kind);
}

Future<void> _show(WidgetTester t, _Repo repo, int deliveries) async {
  final user = AppUser(
    id: 'v1',
    role: UserRole.volunteer,
    name: 'Sana',
    email: 's@example.com',
    verifiedDeliveries: deliveries,
  );
  await t.pumpWidget(
    Provider<AdminRepository>.value(
      value: repo,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [
              for (final kind in CertificateKind.values)
                CertificateSection(user, kind),
            ],
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('no deliveries: both certificates are locked', (t) async {
    await _show(t, _Repo(), 0);
    expect(find.text('Not earned yet'), findsNWidgets(2));
    expect(find.text('Request certificate'), findsNothing);
  });

  testWidgets('first delivery: only the first can be requested', (t) async {
    final repo = _Repo();
    await _show(t, repo, 1);
    expect(find.text('49 more verified deliveries needed.'), findsOneWidget);
    await t.tap(find.text('Request certificate'));
    await t.pumpAndSettle();
    expect(repo.requested, [CertificateKind.firstDelivery]);
  });

  testWidgets('an approved first certificate is shown', (t) async {
    const saved = Certificate(
      kind: CertificateKind.firstDelivery,
      volunteerId: 'v1',
      volunteerName: 'Sana',
      verifiedDeliveries: 1,
      status: CertificateStatus.approved,
      certificateNumber: 'SM-2026-V1-1',
    );
    await _show(t, _Repo(saved), 1);
    expect(find.text('Certificate of Appreciation'), findsOneWidget);
    expect(find.textContaining('first verified food delivery'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
