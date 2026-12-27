import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../domain/donation_filter.dart';
import '../../domain/workflow.dart';
import '../../models/app_user.dart';
import '../../models/delivery.dart';
import '../../models/enums.dart';
import '../../models/records.dart';
import '../../providers/session_provider.dart';
import '../../repositories/admin_repository.dart';
import '../../repositories/notification_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../general/account_screens.dart';
import '../restaurant/restaurant_home.dart' show SplitTabs;
import '../shared/role_shell.dart';
import 'declined_tasks.dart';

class VolunteerHome extends StatelessWidget {
  const VolunteerHome({super.key});

  @override
  Widget build(BuildContext context) => const RoleShell(
    tabs: [
      ShellTab(
        'Home',
        Icons.home_outlined,
        Icons.home,
        _Dashboard(),
        title: 'ShareMeal',
      ),
      ShellTab(
        'Tasks',
        Icons.assignment_outlined,
        Icons.assignment,
        _OpenTasks(),
        title: 'Available tasks',
      ),
      ShellTab(
        'Deliveries',
        Icons.pedal_bike_outlined,
        Icons.pedal_bike,
        _MyDeliveries(),
        title: 'My deliveries',
      ),
      ShellTab('Profile', Icons.person_outline, Icons.person, ProfileTab()),
    ],
  );
}

class CertificateProgress extends StatelessWidget {
  const CertificateProgress(this.user, {super.key, this.onTap});
  final AppUser user;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const target = AppConfig.certificateTarget;
    final n = user.verifiedDeliveries;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.workspace_premium_outlined,
                color: AppColors.accent,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$n verified ${n == 1 ? 'delivery' : 'deliveries'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (onTap != null) const Icon(Icons.chevron_right),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (n / target).clamp(0, 1).toDouble(),
              minHeight: 10,
              backgroundColor: AppColors.primarySoft,
            ),
          ),
          const SizedBox(height: 8),
          Text(switch (n) {
            0 => 'Your first delivery earns a certificate.',
            >= target => 'You have earned both certificates.',
            _ => 'First certificate earned. ${target - n} more until the next.',
          }, style: const TextStyle(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

class _Dashboard extends StatefulWidget {
  const _Dashboard();

  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> {
  final _told = <CertificateKind>{};

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const SizedBox();
    for (final kind in CertificateKind.values) {
      if (Workflow.isCertificateEligible(kind, user.verifiedDeliveries) &&
          _told.add(kind)) {
        context.read<NotificationRepository>().certificateEligible(
          user.id,
          kind,
        );
      }
    }
    return LiveView<List<Delivery>>(
      stream: () => context
          .read<WorkflowRepository>()
          .watchDeliveriesForVolunteer(user.id),
      builder: (context, mine) {
        final active = mine.where((d) => d.status.isActive).toList();
        return PageBody(
          children: [
            Text(
              'Hello, ${user.name}',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),
            VerificationNotice(user),
            CertificateProgress(
              user,
              onTap: () => context.push('/volunteer/certificate'),
            ),
            SectionTitle(
              'Current deliveries',
              actionLabel: 'Find tasks',
              onAction: () => ShellScope.open(context, 1),
            ),
            if (active.isEmpty)
              const EmptyState(
                icon: Icons.pedal_bike_outlined,
                title: 'No active delivery',
                message: 'Accept a task to help food reach people in time.',
              ),
            for (final d in active) DeliveryCard(d),
          ],
        );
      },
    );
  }
}

class _OpenTasks extends StatelessWidget {
  const _OpenTasks();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const SizedBox();
    if (!user.isVerified) {
      return PageBody(children: [VerificationNotice(user)]);
    }
    final declined = context.watch<DeclinedTasks>();
    double? km(Delivery d) => user.location == null || d.pickupLocation == null
        ? null
        : distanceKm(user.location!, d.pickupLocation!);
    return LiveView<List<Delivery>>(
      stream: () => context.read<WorkflowRepository>().watchOpenDeliveries(),
      builder: (context, all) {
        final now = DateTime.now();
        final tasks =
            all
                .where(
                  (d) =>
                      !declined.contains(d.id) && d.pickupDeadline.isAfter(now),
                )
                .toList()
              ..sort(
                (a, b) => (km(a) ?? double.infinity).compareTo(
                  km(b) ?? double.infinity,
                ),
              );
        if (tasks.isEmpty) {
          return const EmptyState(
            icon: Icons.assignment_turned_in_outlined,
            title: 'No tasks right now',
            message: 'New delivery tasks appear here automatically.',
          );
        }
        return PageBody(
          children: [for (final d in tasks) DeliveryCard(d, distance: km(d))],
        );
      },
    );
  }
}

class _MyDeliveries extends StatelessWidget {
  const _MyDeliveries();

  @override
  Widget build(BuildContext context) {
    final id = context.read<SessionProvider>().user!.id;
    return LiveView<List<Delivery>>(
      stream: () =>
          context.read<WorkflowRepository>().watchDeliveriesForVolunteer(id),
      builder: (context, all) => SplitTabs(
        firstLabel: 'Active',
        secondLabel: 'History',
        first: [
          for (final d in all)
            if (d.status.isActive) DeliveryCard(d),
        ],
        second: [
          for (final d in all)
            if (!d.status.isActive) DeliveryCard(d),
        ],
        empty: const EmptyState(
          icon: Icons.pedal_bike_outlined,
          title: 'No deliveries here',
          message: 'Tasks you accept will be listed here.',
        ),
      ),
    );
  }
}

class CertificateScreen extends StatelessWidget {
  const CertificateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('My certificates')),
      body: PageBody(
        children: [
          CertificateProgress(user),
          for (final kind in CertificateKind.values)
            CertificateSection(user, kind),
          const SizedBox(height: Gap.md),
          const Text(
            'Only deliveries confirmed by the receiving NGO are counted, and each one counts once.',
            style: TextStyle(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// One certificate: locked, ready to request, under review or approved.
class CertificateSection extends StatelessWidget {
  const CertificateSection(this.user, this.kind, {super.key});
  final AppUser user;
  final CertificateKind kind;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    final missing = kind.target - user.verifiedDeliveries;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(kind.label),
        if (missing > 0)
          NoticeCard(
            icon: Icons.lock_outline,
            tone: Tone.neutral,
            title: 'Not earned yet',
            message: missing == 1
                ? '1 more verified delivery needed.'
                : '$missing more verified deliveries needed.',
          )
        else
          LiveView<Certificate?>(
            stream: () => repo.watchCertificate(user.id, kind),
            builder: (context, c) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (c?.status == CertificateStatus.approved)
                  _CertificateCard(c!),
                if (c?.status == CertificateStatus.pending)
                  const NoticeCard(
                    icon: Icons.hourglass_top,
                    title: 'Request under review',
                    message: 'An admin is checking your deliveries.',
                  ),
                if (c?.status == CertificateStatus.rejected)
                  NoticeCard(
                    icon: Icons.error_outline,
                    tone: Tone.bad,
                    title: 'Not approved',
                    message: c!.adminNote ?? 'Contact support for details.',
                  ),
                if (c == null || c.status == CertificateStatus.rejected)
                  AsyncButton(
                    label: 'Request certificate',
                    icon: Icons.workspace_premium_outlined,
                    onPressed: () async {
                      await repo.requestCertificate(user, kind);
                      if (context.mounted) {
                        showMessage(context, 'Certificate requested');
                      }
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CertificateCard extends StatelessWidget {
  const _CertificateCard(this.c);
  final Certificate c;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Gap.md),
    padding: const EdgeInsets.all(Gap.lg),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.accent, width: 3),
      borderRadius: BorderRadius.circular(Gap.radius),
    ),
    child: Column(
      children: [
        const Icon(Icons.workspace_premium, size: 64, color: AppColors.accent),
        const SizedBox(height: Gap.sm),
        const Text('Certificate of Appreciation'),
        const SizedBox(height: Gap.sm),
        Text(
          c.volunteerName,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: Gap.sm),
        Text(switch (c.kind) {
          CertificateKind.firstDelivery =>
            'for completing a first verified food delivery with ShareMeal',
          CertificateKind.fiftyDeliveries =>
            'for completing ${c.verifiedDeliveries} verified food deliveries with ShareMeal',
        }, textAlign: TextAlign.center),
        const SizedBox(height: Gap.md),
        Text(
          'No. ${c.certificateNumber}\n${formatDate(c.reviewedAt)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textMuted),
        ),
      ],
    ),
  );
}
