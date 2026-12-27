import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/enums.dart';
import '../../models/records.dart';
import '../../providers/session_provider.dart';
import '../../repositories/admin_repository.dart';
import '../../repositories/notification_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import 'start_screens.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionProvider>().user!;
    final repo = context.read<NotificationRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: LiveView<List<AppNotification>>(
        stream: () => repo.watch(user.id),
        isEmpty: (l) => l.isEmpty,
        empty: const EmptyState(
          icon: Icons.notifications_none,
          title: 'Nothing new',
          message: 'Updates about your donations and deliveries appear here.',
        ),
        builder: (context, items) => PageBody(
          children: [
            if (items.any((n) => !n.read))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => repo.markAllRead(items),
                  child: const Text('Mark all as read'),
                ),
              ),
            for (final n in items)
              AppCard(
                color: n.read ? null : AppColors.primarySoft,
                onTap: () {
                  if (!n.read) repo.markRead(n.id);
                  final path = _target(n, user.role);
                  if (path != null) context.push(path);
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(n.body),
                    const SizedBox(height: 4),
                    Text(
                      formatDateTime(n.createdAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  String? _target(AppNotification n, UserRole role) {
    if (n.type.startsWith('certificate')) return '/volunteer/certificate';
    if (n.refId == null) return null;
    return switch (role) {
      UserRole.volunteer => '/delivery/${n.refId}',
      UserRole.restaurant || UserRole.ngo => '/request/${n.refId}',
      UserRole.admin => null,
    };
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionProvider>();
    final email = session.user?.email ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoRow(Icons.mail_outline, 'Signed in as', email),
                const SizedBox(height: Gap.sm),
                AsyncButton(
                  label: 'Change password',
                  icon: Icons.lock_reset,
                  kind: ButtonKind.outlined,
                  onPressed: () async {
                    await session.sendPasswordReset(email);
                    if (context.mounted) {
                      showMessage(context, 'A reset link was sent to $email');
                    }
                  },
                ),
              ],
            ),
          ),
          const NoticeCard(
            icon: Icons.privacy_tip_outlined,
            tone: Tone.info,
            title: 'Your location',
            message: 'ShareMeal reads your position only when you tap a location button. You can withdraw the permission in Android settings and choose points on the map instead.',
          ),
          AsyncButton(
            label: 'Sign out',
            icon: Icons.logout,
            kind: ButtonKind.danger,
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Sign out?',
                message: 'You will need your password to sign in again.',
                action: 'Sign out',
              );
              if (ok) await session.signOut();
            },
          ),
        ],
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _faq = {
    'Why must my account be verified?': 'An admin checks restaurants, NGOs and volunteers so that donated food is handled by genuine people.',
    'What happens after a request is approved?': 'The requested amount is reserved for the NGO, who then schedules their own pickup or asks for a volunteer.',
    'Can two NGOs reserve the same food?': 'No. Each approval reduces the available amount immediately, and the server refuses anything above it.',
    'When does a delivery count for a volunteer?': 'Only when the NGO confirms that the food arrived. Each delivery counts once.',
    'How do I get a certificate?': 'You can request one after your first verified delivery, and another after 50. An admin reviews and approves it.',
    'Is the food safe?': 'Check the preparation time, expiry, storage and allergens on each donation. Do not distribute food that looks or smells spoiled; report it instead.',
  };

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionProvider>().user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Help and support')),
      body: PageBody(
        children: [
          for (final e in _faq.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ExpansionTile(
                  title: Text(e.key),
                  shape: const Border(),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [Text(e.value)],
                ),
              ),
            ),
          if (user.role != UserRole.admin) ...[
            const SizedBox(height: Gap.sm),
            FilledButton.icon(
              onPressed: () => context.push('/report'),
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Report a problem'),
            ),
            const SectionTitle('My reports'),
            LiveView<List<IssueReport>>(
              compact: true,
              stream: () =>
                  context.read<AdminRepository>().watchMyReports(user.id),
              isEmpty: (l) => l.isEmpty,
              empty: const Text('You have not reported anything.'),
              builder: (context, items) =>
                  Column(children: [for (final r in items) ReportSummary(r)]),
            ),
          ],
        ],
      ),
    );
  }
}

class ReportSummary extends StatelessWidget {
  const ReportSummary(this.report, {super.key, this.footer});
  final IssueReport report;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                report.subject,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            StatusChip(report.status.label, switch (report.status) {
              ReportStatus.open => Tone.waiting,
              ReportStatus.reviewing => Tone.info,
              ReportStatus.resolved => Tone.good,
            }),
          ],
        ),
        Text(
          '${report.category}  ·  ${formatDateTime(report.createdAt)}',
          style: const TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 6),
        Text(report.description),
        if (report.adminNote != null && report.adminNote!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Admin: ${report.adminNote}',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
        ?footer,
      ],
    ),
  );
}

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key, this.refId});
  final String? refId;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  static const _categories = [
    'Food quality',
    'Delivery problem',
    'User behaviour',
    'App problem',
    'Other',
  ];
  final _form = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _description = TextEditingController();
  String _category = _categories.first;

  @override
  void dispose() {
    _subject.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Report a problem')),
    body: Form(
      key: _form,
      child: PageBody(
        children: [
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category'),
            items: [
              for (final c in _categories)
                DropdownMenuItem(value: c, child: Text(c)),
            ],
            onChanged: (v) => _category = v!,
          ),
          const SizedBox(height: 14),
          AppField(
            controller: _subject,
            label: 'Subject',
            validator: Validators.length('Subject', min: 3, max: 120),
          ),
          AppField(
            controller: _description,
            label: 'What happened?',
            lines: 6,
            validator: Validators.length('Description', min: 10, max: 2000),
          ),
          AsyncButton(
            label: 'Send report',
            onPressed: () async {
              if (!_form.currentState!.validate()) return;
              await context.read<AdminRepository>().submitReport(
                reporter: context.read<SessionProvider>().user!,
                category: _category,
                subject: _subject.text.trim(),
                description: _description.text.trim(),
                refId: widget.refId,
              );
              if (!context.mounted) return;
              showMessage(context, 'Report sent. An admin will review it.');
              context.pop();
            },
          ),
        ],
      ),
    ),
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('About ShareMeal')),
    body: PageBody(
      children: [
        const SizedBox(height: Gap.md),
        const Center(child: Brand()),
        const SizedBox(height: Gap.lg),
        const Text(
          'ShareMeal is a food waste and donation network. It connects restaurants that have surplus food with NGOs that distribute it, and with volunteers who carry it between them.',
        ),
        const SectionTitle('How it works'),
        const InfoRow(
          Icons.storefront_outlined,
          'Restaurant',
          'Lists surplus food and approves requests',
        ),
        const InfoRow(
          Icons.volunteer_activism_outlined,
          'NGO',
          'Requests food and confirms receipt',
        ),
        const InfoRow(
          Icons.pedal_bike_outlined,
          'Volunteer',
          'Delivers food and earns a certificate',
        ),
        const SectionTitle('Map data'),
        const Text('© OpenStreetMap contributors'),
        const SizedBox(height: Gap.md),
        OutlinedButton(
          onPressed: () => showLicensePage(
            context: context,
            applicationName: AppConfig.appName,
          ),
          child: const Text('Open-source licences'),
        ),
      ],
    ),
  );
}
