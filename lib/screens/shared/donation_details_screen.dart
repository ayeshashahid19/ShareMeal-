import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/app_user.dart';
import '../../models/donation.dart';
import '../../models/donation_request.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/donation_repository.dart';
import '../../repositories/workflow_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../../widgets/map_widgets.dart';

class DonationDetailsScreen extends StatelessWidget {
  const DonationDetailsScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Donation')),
      body: LiveView<Donation?>(
        stream: () => context.read<DonationRepository>().watch(id),
        isEmpty: (d) => d == null,
        empty: const EmptyState(
          icon: Icons.search_off,
          title: 'Donation not found',
          message: 'It may have been removed.',
        ),
        builder: (context, d) => _Details(d!, user),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.d, this.user);
  final Donation d;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isOwner = d.restaurantId == user.id;
    final canClose =
        (isOwner || user.role == UserRole.admin) &&
        (d.status == DonationStatus.available ||
            d.status == DonationStatus.reserved);
    return PageBody(
      children: [
        FoodImage(d, height: 210),
        const SizedBox(height: Gap.md),
        Text(d.title, style: Theme.of(context).textTheme.headlineMedium),
        Text('${d.restaurantName}  ·  ${d.category}'),
        const SizedBox(height: Gap.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: StatusChip(d.status.label, donationTone(d.status)),
        ),
        const SizedBox(height: Gap.md),
        StatGrid([
          Stat(
            '${d.unit} available',
            '${d.availableQuantity}',
            Icons.inventory_2_outlined,
          ),
          Stat(
            '${d.unit} reserved',
            '${d.reservedQuantity}',
            Icons.bookmark_outline,
          ),
        ]),
        AppCard(
          child: Column(
            children: [
              if (d.description.isNotEmpty)
                InfoRow(Icons.notes, 'Description', d.description),
              InfoRow(
                Icons.soup_kitchen_outlined,
                'Prepared',
                formatDateTime(d.preparedAt),
              ),
              InfoRow(
                Icons.timer_outlined,
                'Collect before',
                '${formatDateTime(d.pickupDeadline)} (${timeLeft(d.pickupDeadline, now)})',
              ),
              InfoRow(
                Icons.event_busy_outlined,
                'Expires',
                formatDateTime(d.expiresAt),
              ),
              InfoRow(Icons.ac_unit, 'Storage', d.storage),
              InfoRow(Icons.warning_amber, 'Allergens', d.allergens),
              InfoRow(
                Icons.place_outlined,
                'Pickup address',
                [
                  d.address,
                  d.area,
                  d.city,
                ].where((s) => s.isNotEmpty).join(', '),
              ),
            ],
          ),
        ),
        if (d.location != null)
          MiniMap(
            pins: [
              MapPin(d.location!, Icons.storefront, label: d.restaurantName),
            ],
          ),
        const SizedBox(height: Gap.md),
        if (user.role == UserRole.ngo) _RequestArea(d, user),
        if (isOwner && d.isEditable)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton.icon(
              onPressed: () =>
                  context.push('/restaurant/donations/${d.id}/edit'),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit donation'),
            ),
          ),
        if (canClose)
          AsyncButton(
            label: 'Close donation',
            icon: Icons.block,
            kind: ButtonKind.danger,
            onPressed: () async {
              final repo = context.read<DonationRepository>();
              final ok = await confirm(
                context,
                title: 'Close this donation?',
                message: 'No new requests can be approved. Food that is already reserved can still be collected.',
                action: 'Close donation',
                danger: true,
              );
              if (ok) await repo.close(d.id);
            },
          ),
      ],
    );
  }
}

/// Lets an NGO request food, or shows the request it already made.
class _RequestArea extends StatelessWidget {
  const _RequestArea(this.donation, this.ngo);
  final Donation donation;
  final AppUser ngo;

  @override
  Widget build(BuildContext context) => LiveView<DonationRequest?>(
    compact: true,
    stream: () => context.read<WorkflowRepository>().watchRequest(
      DonationRequest.idFor(donation.id, ngo.id),
    ),
    builder: (context, request) {
      if (request != null && request.status != RequestStatus.cancelled) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle('Your request'),
            RequestCard(request, viewerIsNgo: true),
          ],
        );
      }
      if (!donation.isRequestable(DateTime.now())) {
        return const NoticeCard(
          icon: Icons.info_outline,
          tone: Tone.neutral,
          title: 'Not available',
          message: 'This donation can no longer be requested.',
        );
      }
      if (!ngo.isVerified) return VerificationNotice(ngo);
      return FilledButton.icon(
        icon: const Icon(Icons.volunteer_activism_outlined),
        label: const Text('Request this food'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => _RequestSheet(donation, ngo),
        ),
      );
    },
  );
}

class _RequestSheet extends StatefulWidget {
  const _RequestSheet(this.donation, this.ngo);
  final Donation donation;
  final AppUser ngo;

  @override
  State<_RequestSheet> createState() => _RequestSheetState();
}

class _RequestSheetState extends State<_RequestSheet> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.donation;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Request ${d.title}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text('${d.availableQuantity} ${d.unit} available'),
              const SizedBox(height: Gap.md),
              AppField(
                controller: _quantity,
                label: 'Quantity in ${d.unit}',
                icon: Icons.numbers,
                keyboard: TextInputType.number,
                validator: (v) => Validators.quantity(
                  v,
                  max: d.availableQuantity,
                  unit: d.unit,
                ),
              ),
              AppField(
                controller: _note,
                label: 'Note to the restaurant (optional)',
                lines: 3,
                validator: Validators.length('Note', max: 500),
              ),
              AsyncButton(
                label: 'Send request',
                onPressed: () async {
                  if (!_form.currentState!.validate()) return;
                  try {
                    await context.read<WorkflowRepository>().requestFood(
                      donation: d,
                      ngo: widget.ngo,
                      quantity: int.parse(_quantity.text.trim()),
                      note: _note.text.trim(),
                    );
                  } catch (_) {
                    // Close first, so the error is not hidden by the sheet.
                    if (context.mounted) Navigator.pop(context);
                    rethrow;
                  }
                  if (!context.mounted) return;
                  showMessage(context, 'Request sent to ${d.restaurantName}');
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
