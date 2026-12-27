import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/delivery.dart';
import '../../models/donation_request.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/workflow_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/pick_date_time.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../../widgets/map_widgets.dart';
import 'delivery_details_screen.dart';

class RequestDetailsScreen extends StatelessWidget {
  const RequestDetailsScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<WorkflowRepository>();
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food request'),
        actions: [
          if (user.role != UserRole.admin)
            IconButton(
              tooltip: 'Report a problem',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => context.push('/report?ref=$id'),
            ),
        ],
      ),
      body: LiveView<DonationRequest?>(
        stream: () => repo.watchRequest(id),
        isEmpty: (r) => r == null,
        empty: const EmptyState(
          icon: Icons.search_off,
          title: 'Request not found',
          message: 'It may have been removed.',
        ),
        builder: (context, request) {
          final r = request!;
          final isNgo = r.ngoId == user.id;
          final isRestaurant = r.restaurantId == user.id;
          return PageBody(
            children: [
              Text(
                r.donationTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text('${r.quantity} ${r.unit}'),
              const SizedBox(height: Gap.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(r.status.label, requestTone(r.status)),
              ),
              const SizedBox(height: Gap.md),
              if (r.status == RequestStatus.rejected &&
                  (r.rejectReason ?? '').isNotEmpty)
                NoticeCard(
                  icon: Icons.info_outline,
                  tone: Tone.bad,
                  title: 'Reason',
                  message: r.rejectReason!,
                ),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(
                      Icons.storefront_outlined,
                      'Restaurant',
                      r.restaurantName,
                    ),
                    InfoRow(
                      Icons.place_outlined,
                      'Pickup address',
                      r.pickupAddress,
                    ),
                    InfoRow(
                      Icons.timer_outlined,
                      'Collect before',
                      formatDateTime(r.pickupDeadline),
                    ),
                    InfoRow(
                      Icons.volunteer_activism_outlined,
                      'NGO',
                      r.ngoName,
                    ),
                    if (r.note.isNotEmpty) InfoRow(Icons.notes, 'Note', r.note),
                    if (r.scheduledAt != null)
                      InfoRow(
                        Icons.event_available_outlined,
                        'NGO will collect at',
                        formatDateTime(r.scheduledAt),
                      ),
                    if (r.completedAt != null)
                      InfoRow(
                        Icons.check_circle_outline,
                        'Received',
                        formatDateTime(r.completedAt),
                      ),
                  ],
                ),
              ),
              if (isRestaurant && r.status == RequestStatus.pending)
                _RestaurantDecision(r),
              if (isNgo && r.status == RequestStatus.approved)
                _ChooseCollection(r),
              if (r.status == RequestStatus.delivery ||
                  r.status == RequestStatus.completed)
                _DeliverySection(r, isNgo: isNgo),
              if (isNgo && r.status == RequestStatus.scheduled) ...[
                if (r.pickupLocation != null)
                  MiniMap(
                    pins: [
                      MapPin(
                        r.pickupLocation!,
                        Icons.storefront,
                        label: r.restaurantName,
                      ),
                    ],
                  ),
                const SizedBox(height: Gap.md),
                _ConfirmReceipt(r),
              ],
              if (isNgo &&
                  !r.status.isFinal &&
                  r.status != RequestStatus.delivery)
                CancelRequestButton(r),
            ],
          );
        },
      ),
    );
  }
}

class _RestaurantDecision extends StatelessWidget {
  const _RestaurantDecision(this.request);
  final DonationRequest request;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<WorkflowRepository>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AsyncButton(
          label: 'Approve ${request.quantity} ${request.unit}',
          icon: Icons.check,
          onPressed: () async {
            await repo.approve(request);
            if (context.mounted) showMessage(context, 'Request approved');
          },
        ),
        const SizedBox(height: 10),
        AsyncButton(
          label: 'Reject',
          kind: ButtonKind.danger,
          onPressed: () async {
            final reason = await askText(
              context,
              title: 'Reject request?',
              label: 'Reason (optional)',
              action: 'Reject',
            );
            if (reason != null) await repo.reject(request, reason);
          },
        ),
      ],
    );
  }
}

class _ChooseCollection extends StatelessWidget {
  const _ChooseCollection(this.request);
  final DonationRequest request;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<WorkflowRepository>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('How will you collect it?'),
        AsyncButton(
          label: 'Request a volunteer',
          icon: Icons.pedal_bike_outlined,
          onPressed: () async {
            final ok = await confirm(
              context,
              title: 'Request a volunteer?',
              message: 'Verified volunteers will see the pickup address and your address.',
              action: 'Request',
            );
            if (ok) await repo.requestVolunteer(request);
          },
        ),
        const SizedBox(height: 10),
        AsyncButton(
          label: 'We will collect it ourselves',
          icon: Icons.directions_walk,
          kind: ButtonKind.outlined,
          onPressed: () async {
            final now = DateTime.now();
            if (!request.pickupDeadline.isAfter(now)) {
              showMessage(context, 'The pickup deadline has passed.');
              return;
            }
            final at = await pickDateTime(
              context,
              initial: now.add(const Duration(minutes: 30)),
              first: now,
              last: request.pickupDeadline,
            );
            if (at != null) await repo.scheduleSelfPickup(request, at);
          },
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

class _DeliverySection extends StatelessWidget {
  const _DeliverySection(this.request, {required this.isNgo});
  final DonationRequest request;
  final bool isNgo;

  @override
  Widget build(BuildContext context) => LiveView<Delivery?>(
    compact: true,
    stream: () => context.read<WorkflowRepository>().watchDelivery(request.id),
    builder: (context, delivery) {
      if (delivery == null) return const SizedBox(); // Self-collected.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Volunteer delivery'),
          DeliveryProgress(delivery),
          if (isNgo && delivery.status == DeliveryStatus.delivered)
            _ConfirmReceipt(request),
          if (isNgo && delivery.status == DeliveryStatus.open)
            CancelRequestButton(request),
        ],
      );
    },
  );
}

class _ConfirmReceipt extends StatelessWidget {
  const _ConfirmReceipt(this.request);
  final DonationRequest request;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AsyncButton(
      label: 'Confirm food received',
      icon: Icons.verified_outlined,
      onPressed: () async {
        final repo = context.read<WorkflowRepository>();
        final ok = await confirm(
          context,
          title: 'Did you receive the food?',
          message:
              'Confirm only after you have checked it. This cannot be undone.',
          action: 'Yes, received',
        );
        if (!ok) return;
        await repo.confirmReceipt(request);
        if (context.mounted) showMessage(context, 'Receipt confirmed');
      },
    ),
  );
}

class CancelRequestButton extends StatelessWidget {
  const CancelRequestButton(this.request, {super.key});
  final DonationRequest request;

  @override
  Widget build(BuildContext context) => AsyncButton(
    label: 'Cancel request',
    kind: ButtonKind.danger,
    onPressed: () async {
      final repo = context.read<WorkflowRepository>();
      final ok = await confirm(
        context,
        title: 'Cancel this request?',
        message: 'Any reserved food becomes available to other NGOs again.',
        action: 'Cancel request',
        danger: true,
      );
      if (ok) await repo.cancelRequest(request);
    },
  );
}
