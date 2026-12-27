import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/delivery.dart';
import '../../models/donation.dart';
import '../../models/donation_request.dart';
import '../../models/enums.dart';
import '../../models/records.dart';
import '../../repositories/admin_repository.dart';
import '../../repositories/donation_repository.dart';
import '../../repositories/notification_repository.dart';
import '../../repositories/user_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../services/image_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/errors.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../general/account_screens.dart';
import '../general/info_screens.dart';
import '../shared/role_shell.dart';

class AdminHome extends StatelessWidget {
  const AdminHome({super.key});

  @override
  Widget build(BuildContext context) => const RoleShell(
    tabs: [
      ShellTab(
        'Overview',
        Icons.dashboard_outlined,
        Icons.dashboard,
        _Overview(),
        title: 'Admin overview',
      ),
      ShellTab('Users', Icons.group_outlined, Icons.group, _Users()),
      ShellTab(
        'Activity',
        Icons.monitor_heart_outlined,
        Icons.monitor_heart,
        _Activity(),
      ),
      ShellTab(
        'Reviews',
        Icons.fact_check_outlined,
        Icons.fact_check,
        _Reviews(),
      ),
      ShellTab('Profile', Icons.person_outline, Icons.person, ProfileTab()),
    ],
  );
}

class _Overview extends StatefulWidget {
  const _Overview();

  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  late Future<PlatformStats> _stats = _load();

  Future<PlatformStats> _load() => context.read<AdminRepository>().loadStats();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _stats,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      void reload() => setState(() => _stats = _load());
      if (s.hasError) {
        return ErrorView(message: friendlyError(s.error!), onRetry: reload);
      }
      final v = s.data!;
      Stat stat(String label, String key, IconData icon, int tab) => Stat(
        label,
        '${v[key]}',
        icon,
        onTap: () => ShellScope.open(context, tab),
      );
      return PageBody(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Needs attention',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: reload,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          StatGrid([
            stat(
              'Accounts to verify',
              'pendingVerifications',
              Icons.verified_user_outlined,
              1,
            ),
            stat('Open reports', 'openReports', Icons.flag_outlined, 3),
            stat(
              'Certificates to review',
              'pendingCertificates',
              Icons.workspace_premium_outlined,
              3,
            ),
            stat(
              'Waiting for volunteer',
              'openDeliveries',
              Icons.pedal_bike_outlined,
              2,
            ),
          ]),
          const SectionTitle('Community'),
          StatGrid([
            stat('Restaurants', 'restaurants', Icons.storefront_outlined, 1),
            stat('NGOs', 'ngos', Icons.volunteer_activism_outlined, 1),
            stat('Volunteers', 'volunteers', Icons.group_outlined, 1),
          ]),
          const SectionTitle('Impact'),
          StatGrid([
            stat('Donations listed', 'donations', Icons.rice_bowl_outlined, 2),
            stat('Available now', 'availableDonations', Icons.storefront, 2),
            stat('Requests', 'requests', Icons.receipt_long_outlined, 2),
            stat(
              'Requests received',
              'completedRequests',
              Icons.check_circle_outline,
              2,
            ),
            stat(
              'Verified deliveries',
              'verifiedDeliveries',
              Icons.verified_outlined,
              2,
            ),
          ]),
        ],
      );
    },
  );
}

/// Scrollable tab bar with one live list per tab.
class _ListTabs extends StatelessWidget {
  const _ListTabs(this.tabs);
  final Map<String, Widget> tabs;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tabs.length,
    child: Column(
      children: [
        TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final t in tabs.keys) Tab(text: t)],
        ),
        Expanded(child: TabBarView(children: tabs.values.toList())),
      ],
    ),
  );
}

class _LiveList<T> extends StatelessWidget {
  const _LiveList({required this.stream, required this.item});
  final Stream<List<T>> Function() stream;
  final Widget Function(T) item;

  @override
  Widget build(BuildContext context) => LiveView<List<T>>(
    stream: stream,
    isEmpty: (l) => l.isEmpty,
    empty: const EmptyState(
      icon: Icons.inbox_outlined,
      title: 'Nothing here',
      message: 'There is nothing to show in this list.',
    ),
    builder: (context, items) => ListView.builder(
      padding: Gap.page,
      itemCount: items.length,
      itemBuilder: (context, i) => item(items[i]),
    ),
  );
}

class _Users extends StatelessWidget {
  const _Users();

  @override
  Widget build(BuildContext context) {
    final repo = context.read<UserRepository>();
    Widget list(Stream<List<AppUser>> Function() stream) => _LiveList<AppUser>(
      stream: stream,
      item: (u) => AppCard(
        onTap: () => context.push('/admin/users/${u.id}'),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    u.displayName,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${u.role.label}  ·  ${u.city.isEmpty ? 'No city' : u.city}',
                  ),
                  const SizedBox(height: 6),
                  u.suspended
                      ? const StatusChip('Suspended', Tone.bad)
                      : StatusChip(
                          u.verificationStatus.label,
                          verificationTone(u.verificationStatus),
                        ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
    return _ListTabs({
      'To verify': list(repo.watchPendingVerification),
      'Restaurants': list(() => repo.watchByRole(UserRole.restaurant)),
      'NGOs': list(() => repo.watchByRole(UserRole.ngo)),
      'Volunteers': list(() => repo.watchByRole(UserRole.volunteer)),
    });
  }
}

class _Activity extends StatelessWidget {
  const _Activity();

  @override
  Widget build(BuildContext context) {
    final workflow = context.read<WorkflowRepository>();
    return _ListTabs({
      'Donations': _LiveList<Donation>(
        stream: context.read<DonationRepository>().watchAll,
        item: DonationCard.new,
      ),
      'Requests': _LiveList<DonationRequest>(
        stream: workflow.watchAllRequests,
        item: (r) => RequestCard(r, viewerIsNgo: false),
      ),
      'Deliveries': _LiveList<Delivery>(
        stream: workflow.watchAllDeliveries,
        item: DeliveryCard.new,
      ),
    });
  }
}

class _Reviews extends StatelessWidget {
  const _Reviews();

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    return _ListTabs({
      'Certificates': _LiveList<Certificate>(
        stream: repo.watchCertificates,
        item: _CertificateReview.new,
      ),
      'Reports': _LiveList<IssueReport>(
        stream: repo.watchReports,
        item: _ReportReview.new,
      ),
    });
  }
}

class _CertificateReview extends StatelessWidget {
  const _CertificateReview(this.c);
  final Certificate c;

  Future<void> _review(BuildContext context, bool approve) async {
    final repo = context.read<AdminRepository>();
    final notifications = context.read<NotificationRepository>();
    String? note;
    if (approve) {
      final ok = await confirm(
        context,
        title: 'Approve ${c.kind.label.toLowerCase()}?',
        message:
            '${c.volunteerName}. Verified deliveries: ${c.verifiedDeliveries}.',
        action: 'Approve',
      );
      if (!ok) return;
    } else {
      note = await askText(
        context,
        title: 'Reject request?',
        label: 'Reason',
        action: 'Reject',
        min: 3,
      );
      if (note == null) return;
    }
    await repo.reviewCertificate(c, approve: approve, note: note);
    await notifications.send(
      to: c.volunteerId,
      type: 'certificate_reviewed',
      title: approve ? 'Certificate approved' : 'Certificate not approved',
      body: approve ? '${c.kind.label} is ready to view.' : note!,
    );
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(c.volunteerName, style: Theme.of(context).textTheme.titleMedium),
        Text(c.kind.label),
        Text('Verified deliveries: ${c.verifiedDeliveries}'),
        const SizedBox(height: 8),
        StatusChip(c.status.label, switch (c.status) {
          CertificateStatus.pending => Tone.waiting,
          CertificateStatus.approved => Tone.good,
          CertificateStatus.rejected => Tone.bad,
        }),
        if (c.status == CertificateStatus.pending) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AsyncButton(
                  label: 'Reject',
                  kind: ButtonKind.danger,
                  onPressed: () => _review(context, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AsyncButton(
                  label: 'Approve',
                  onPressed: () => _review(context, true),
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _ReportReview extends StatelessWidget {
  const _ReportReview(this.r);
  final IssueReport r;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    return ReportSummary(
      r,
      footer: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('From ${r.reporterName} (${r.reporterRole})'),
            if (r.status != ReportStatus.resolved) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  if (r.status == ReportStatus.open) ...[
                    Expanded(
                      child: AsyncButton(
                        label: 'Start review',
                        kind: ButtonKind.outlined,
                        onPressed: () => repo.updateReport(
                          r.id,
                          ReportStatus.reviewing,
                          r.adminNote,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: AsyncButton(
                      label: 'Resolve',
                      onPressed: () async {
                        final note = await askText(
                          context,
                          title: 'Resolve report',
                          label: 'What was done?',
                          action: 'Resolve',
                          min: 3,
                        );
                        if (note != null) {
                          await repo.updateReport(
                            r.id,
                            ReportStatus.resolved,
                            note,
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class AdminUserScreen extends StatelessWidget {
  const AdminUserScreen({super.key, required this.id});
  final String id;

  Future<void> _decide(
    BuildContext context,
    AppUser u,
    VerificationStatus status,
  ) async {
    final users = context.read<UserRepository>();
    final notifications = context.read<NotificationRepository>();
    final approve = status == VerificationStatus.verified;
    String? note;
    if (!approve) {
      note = await askText(
        context,
        title: 'Reject verification?',
        label: 'Reason shown to the user',
        action: 'Reject',
        min: 3,
      );
      if (note == null) return;
    }
    await users.review(u.id, status, note);
    await notifications.send(
      to: u.id,
      type: 'verification',
      title: approve ? 'Account verified' : 'Verification not approved',
      body: approve ? 'You can now use all ShareMeal features.' : note!,
    );
    if (context.mounted) {
      showMessage(context, approve ? 'Account verified' : 'Request rejected');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('User')),
    body: LiveView<AppUser?>(
      stream: () => context.read<UserRepository>().watch(id),
      isEmpty: (u) => u == null,
      empty: const EmptyState(
        icon: Icons.person_off_outlined,
        title: 'User not found',
        message: 'This account does not exist.',
      ),
      builder: (context, user) {
        final u = user!;
        return PageBody(
          children: [
            Text(
              u.displayName,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(u.role.label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                StatusChip(
                  u.verificationStatus.label,
                  verificationTone(u.verificationStatus),
                ),
                if (u.suspended) const StatusChip('Suspended', Tone.bad),
              ],
            ),
            const SizedBox(height: Gap.md),
            AppCard(child: UserDetails(u)),
            if (u.role == UserRole.volunteer)
              AppCard(
                child: InfoRow(
                  Icons.verified_outlined,
                  'Verified deliveries',
                  '${u.verifiedDeliveries}',
                ),
              ),
            if (u.verificationDocPath != null)
              _PrivateImage(u.verificationDocPath!)
            else
              const NoticeCard(
                icon: Icons.image_not_supported_outlined,
                tone: Tone.neutral,
                title: 'No document photo',
                message: 'Check the written details carefully.',
              ),
            const SizedBox(height: Gap.sm),
            if (u.verificationStatus == VerificationStatus.pending)
              Row(
                children: [
                  Expanded(
                    child: AsyncButton(
                      label: 'Reject',
                      kind: ButtonKind.danger,
                      onPressed: () =>
                          _decide(context, u, VerificationStatus.rejected),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AsyncButton(
                      label: 'Verify',
                      onPressed: () =>
                          _decide(context, u, VerificationStatus.verified),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            if (u.role != UserRole.admin)
              AsyncButton(
                label: u.suspended ? 'Restore account' : 'Suspend account',
                kind: u.suspended ? ButtonKind.outlined : ButtonKind.danger,
                onPressed: () async {
                  final repo = context.read<UserRepository>();
                  final ok = await confirm(
                    context,
                    title: u.suspended
                        ? 'Restore account?'
                        : 'Suspend account?',
                    message: u.suspended
                        ? '${u.displayName} will be able to use ShareMeal again.'
                        : '${u.displayName} will lose access immediately.',
                    action: u.suspended ? 'Restore' : 'Suspend',
                    danger: !u.suspended,
                  );
                  if (ok) await repo.setSuspended(u.id, !u.suspended);
                },
              ),
          ],
        );
      },
    ),
  );
}

/// Shows a private Storage file without creating a public link.
class _PrivateImage extends StatefulWidget {
  const _PrivateImage(this.path);
  final String path;

  @override
  State<_PrivateImage> createState() => _PrivateImageState();
}

class _PrivateImageState extends State<_PrivateImage> {
  late final Future<Uint8List?> _bytes = context.read<ImageService>().download(
    widget.path,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (s.data == null) return const Text('Document could not be loaded.');
      return ClipRRect(
        borderRadius: BorderRadius.circular(Gap.radius),
        child: InteractiveViewer(
          child: Image.memory(s.data!, semanticLabel: 'Verification document'),
        ),
      );
    },
  );
}
