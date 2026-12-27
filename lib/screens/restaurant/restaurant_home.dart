import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/donation.dart';
import '../../models/donation_request.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/donation_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../general/account_screens.dart';
import '../shared/role_shell.dart';

class RestaurantHome extends StatelessWidget {
  const RestaurantHome({super.key});

  @override
  Widget build(BuildContext context) => RoleShell(
    tabs: const [
      ShellTab(
        'Home',
        Icons.home_outlined,
        Icons.home,
        _Dashboard(),
        title: 'ShareMeal',
      ),
      ShellTab(
        'Donations',
        Icons.rice_bowl_outlined,
        Icons.rice_bowl,
        _MyDonations(),
        title: 'My donations',
      ),
      ShellTab(
        'Requests',
        Icons.inbox_outlined,
        Icons.inbox,
        _IncomingRequests(),
        title: 'NGO requests',
      ),
      ShellTab('Profile', Icons.person_outline, Icons.person, ProfileTab()),
    ],
    fab: (tab) => tab > 1 ? null : const _AddButton(),
  );
}

class _AddButton extends StatelessWidget {
  const _AddButton();

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    onPressed: () {
      if (context.read<SessionProvider>().user!.isVerified) {
        context.push('/restaurant/donations/new');
      } else {
        showMessage(context, 'Your account must be verified first.');
      }
    },
    icon: const Icon(Icons.add),
    label: const Text('Donate food'),
  );
}

class _Dashboard extends StatelessWidget {
  const _Dashboard();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const SizedBox();
    final now = DateTime.now();
    return LiveView<List<Donation>>(
      stream: () =>
          context.read<DonationRepository>().watchByRestaurant(user.id),
      builder: (context, donations) {
        final active = donations.where((d) => d.isActive(now)).toList();
        final shared = donations.fold(0, (n, d) => n + d.deliveredQuantity);
        return LiveView<List<DonationRequest>>(
          stream: () => context
              .read<WorkflowRepository>()
              .watchRequestsForRestaurant(user.id),
          builder: (context, requests) {
            final pending = requests
                .where((r) => r.status == RequestStatus.pending)
                .toList();
            return PageBody(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Text(
                  'Hello, ${user.displayName}',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 16),
                VerificationNotice(user),
                StatGrid([
                  Stat(
                    'Active donations',
                    '${active.length}',
                    Icons.rice_bowl_outlined,
                    onTap: () => ShellScope.open(context, 1),
                  ),
                  Stat(
                    'New requests',
                    '${pending.length}',
                    Icons.inbox_outlined,
                    onTap: () => ShellScope.open(context, 2),
                  ),
                  Stat('Portions shared', '$shared', Icons.favorite_outline),
                  Stat(
                    'All donations',
                    '${donations.length}',
                    Icons.history,
                    onTap: () => ShellScope.open(context, 1),
                  ),
                ]),
                if (pending.isNotEmpty) ...[
                  const SectionTitle('Waiting for your decision'),
                  for (final r in pending.take(3))
                    RequestCard(r, viewerIsNgo: false),
                ],
                const SectionTitle('Active donations'),
                if (active.isEmpty)
                  const EmptyState(
                    icon: Icons.rice_bowl_outlined,
                    title: 'No active donations',
                    message: 'Have food left today? List it in a minute.',
                  ),
                for (final d in active.take(3)) DonationCard(d),
              ],
            );
          },
        );
      },
    );
  }
}

/// Two tabs over one live list.
class SplitTabs extends StatelessWidget {
  const SplitTabs({
    super.key,
    required this.first,
    required this.second,
    required this.firstLabel,
    required this.secondLabel,
    required this.empty,
  });
  final String firstLabel;
  final String secondLabel;
  final List<Widget> first;
  final List<Widget> second;
  final Widget empty;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        TabBar(
          tabs: [
            Tab(text: '$firstLabel (${first.length})'),
            Tab(text: '$secondLabel (${second.length})'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              for (final items in [first, second])
                items.isEmpty
                    ? empty
                    : PageBody(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        children: items,
                      ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _MyDonations extends StatelessWidget {
  const _MyDonations();

  @override
  Widget build(BuildContext context) {
    final id = context.read<SessionProvider>().user!.id;
    return LiveView<List<Donation>>(
      stream: () => context.read<DonationRepository>().watchByRestaurant(id),
      builder: (context, all) {
        final now = DateTime.now();
        return SplitTabs(
          firstLabel: 'Active',
          secondLabel: 'History',
          first: [
            for (final d in all)
              if (d.isActive(now)) DonationCard(d),
          ],
          second: [
            for (final d in all)
              if (!d.isActive(now)) DonationCard(d),
          ],
          empty: const EmptyState(
            icon: Icons.rice_bowl_outlined,
            title: 'Nothing here yet',
            message: 'Your donations will be listed here.',
          ),
        );
      },
    );
  }
}

class _IncomingRequests extends StatelessWidget {
  const _IncomingRequests();

  @override
  Widget build(BuildContext context) {
    final id = context.read<SessionProvider>().user!.id;
    return LiveView<List<DonationRequest>>(
      stream: () =>
          context.read<WorkflowRepository>().watchRequestsForRestaurant(id),
      builder: (context, all) => SplitTabs(
        firstLabel: 'Active',
        secondLabel: 'History',
        first: [
          for (final r in all)
            if (!r.status.isFinal) RequestCard(r, viewerIsNgo: false),
        ],
        second: [
          for (final r in all)
            if (r.status.isFinal) RequestCard(r, viewerIsNgo: false),
        ],
        empty: const EmptyState(
          icon: Icons.inbox_outlined,
          title: 'No requests',
          message: 'NGO requests for your food will appear here.',
        ),
      ),
    );
  }
}
