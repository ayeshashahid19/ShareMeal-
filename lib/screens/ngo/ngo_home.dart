import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../domain/donation_filter.dart';
import '../../models/donation.dart';
import '../../models/donation_request.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/donation_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../services/location_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../../widgets/map_widgets.dart';
import '../general/account_screens.dart';
import '../restaurant/restaurant_home.dart' show SplitTabs;
import '../shared/map_picker_screen.dart';
import '../shared/role_shell.dart';

class NgoHome extends StatelessWidget {
  const NgoHome({super.key});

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
        'Discover',
        Icons.explore_outlined,
        Icons.explore,
        _Discover(),
        title: 'Find food',
      ),
      ShellTab(
        'Requests',
        Icons.receipt_long_outlined,
        Icons.receipt_long,
        _MyRequests(),
        title: 'My requests',
      ),
      ShellTab('Profile', Icons.person_outline, Icons.person, ProfileTab()),
    ],
  );
}

class _Dashboard extends StatelessWidget {
  const _Dashboard();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const SizedBox();
    return LiveView<List<DonationRequest>>(
      stream: () =>
          context.read<WorkflowRepository>().watchRequestsForNgo(user.id),
      builder: (context, requests) => LiveView<List<Donation>>(
        stream: () => context.read<DonationRepository>().watchAvailable(),
        builder: (context, donations) {
          final nearby = const DonationFilter().apply(
            donations,
            DateTime.now(),
            user.location,
          );
          final active = requests.where((r) => !r.status.isFinal).toList();
          final received = requests.where(
            (r) => r.status == RequestStatus.completed,
          );
          final portions = received.fold(0, (n, r) => n + r.quantity);
          return PageBody(
            children: [
              Text(
                'Hello, ${user.displayName}',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              VerificationNotice(user),
              StatGrid([
                Stat(
                  'Available now',
                  '${nearby.length}',
                  Icons.explore_outlined,
                  onTap: () => ShellScope.open(context, 1),
                ),
                Stat(
                  'Active requests',
                  '${active.length}',
                  Icons.receipt_long_outlined,
                  onTap: () => ShellScope.open(context, 2),
                ),
                Stat(
                  'Donations received',
                  '${received.length}',
                  Icons.check_circle_outline,
                ),
                Stat('Portions received', '$portions', Icons.favorite_outline),
              ]),
              if (active.isNotEmpty) ...[
                const SectionTitle('In progress'),
                for (final r in active.take(3))
                  RequestCard(r, viewerIsNgo: true),
              ],
              SectionTitle(
                user.location == null ? 'Available food' : 'Closest to you',
                actionLabel: 'See all',
                onAction: () => ShellScope.open(context, 1),
              ),
              if (nearby.isEmpty)
                const EmptyState(
                  icon: Icons.rice_bowl_outlined,
                  title: 'No food available right now',
                  message:
                      'New donations appear here as soon as they are listed.',
                ),
              for (final d in nearby.take(3))
                DonationCard(d, distance: _distance(user.location, d)),
            ],
          );
        },
      ),
    );
  }
}

double? _distance(LatLng? origin, Donation d) =>
    origin == null || d.location == null
    ? null
    : distanceKm(origin, d.location!);

class _Discover extends StatefulWidget {
  const _Discover();

  @override
  State<_Discover> createState() => _DiscoverState();
}

class _DiscoverState extends State<_Discover> {
  final _search = TextEditingController();
  late LatLng? _origin = context.read<SessionProvider>().user?.location;
  String? _category;
  double? _maxKm;
  bool _map = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location),
              title: const Text('Use my current location'),
              onTap: () => Navigator.pop(context, 'gps'),
            ),
            ListTile(
              leading: const Icon(Icons.map_outlined),
              title: const Text('Choose a point on the map'),
              onTap: () => Navigator.pop(context, 'map'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    try {
      final p = choice == 'gps'
          ? await context.read<LocationService>().current()
          : await pickLocation(context, _origin);
      if (p != null && mounted) setState(() => _origin = p);
    } on LocationException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Food, restaurant, area or city',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: _map ? 'Show list' : 'Show map',
              onPressed: () => setState(() => _map = !_map),
              icon: Icon(_map ? Icons.view_list_outlined : Icons.map_outlined),
            ),
          ],
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          spacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.near_me_outlined, size: 18),
              label: Text(_origin == null ? 'Set location' : 'Location set'),
              onPressed: _locate,
            ),
            for (final km in const [5.0, 10.0, 25.0])
              FilterChip(
                label: Text('${km.round()} km'),
                selected: _maxKm == km,
                onSelected: (on) {
                  if (on && _origin == null) {
                    showMessage(context, 'Set a location first.');
                    return;
                  }
                  setState(() => _maxKm = on ? km : null);
                },
              ),
            for (final c in foodCategories)
              FilterChip(
                label: Text(c),
                selected: _category == c,
                onSelected: (on) => setState(() => _category = on ? c : null),
              ),
          ],
        ),
      ),
      Expanded(
        child: LiveView<List<Donation>>(
          stream: () => context.read<DonationRepository>().watchAvailable(),
          builder: (context, all) {
            final found = DonationFilter(
              query: _search.text,
              category: _category,
              maxKm: _maxKm,
            ).apply(all, DateTime.now(), _origin);
            if (_map) return _mapView(found);
            if (found.isEmpty) {
              return const EmptyState(
                icon: Icons.search_off,
                title: 'No matching food',
                message: 'Try another search, category or a larger distance.',
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: found.length,
              itemBuilder: (context, i) => DonationCard(
                found[i],
                distance: _distance(_origin, found[i]),
              ),
            );
          },
        ),
      ),
    ],
  );

  Widget _mapView(List<Donation> found) {
    final hidden = found.where((d) => d.location == null).length;
    return Column(
      children: [
        Expanded(
          child: AppMap(
            // Rebuild the camera when the search origin changes.
            key: ValueKey(_origin),
            center: _origin,
            zoom: 12,
            pins: [
              if (_origin != null)
                MapPin(
                  _origin!,
                  Icons.person,
                  label: 'Your search location',
                  color: AppColors.info,
                ),
              for (final d in found)
                if (d.location != null)
                  MapPin(
                    d.location!,
                    categoryIcon(d.category),
                    label: d.title,
                    onTap: () => context.push('/donation/${d.id}'),
                  ),
            ],
          ),
        ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              '$hidden without a map location. See the list for all food.',
            ),
          ),
      ],
    );
  }
}

class _MyRequests extends StatelessWidget {
  const _MyRequests();

  @override
  Widget build(BuildContext context) {
    final id = context.read<SessionProvider>().user!.id;
    return LiveView<List<DonationRequest>>(
      stream: () => context.read<WorkflowRepository>().watchRequestsForNgo(id),
      builder: (context, all) => SplitTabs(
        firstLabel: 'Active',
        secondLabel: 'History',
        first: [
          for (final r in all)
            if (!r.status.isFinal) RequestCard(r, viewerIsNgo: true),
        ],
        second: [
          for (final r in all)
            if (r.status.isFinal) RequestCard(r, viewerIsNgo: true),
        ],
        empty: const EmptyState(
          icon: Icons.receipt_long_outlined,
          title: 'No requests here',
          message: 'Find food in Discover and send a request.',
        ),
      ),
    );
  }
}
