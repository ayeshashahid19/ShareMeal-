import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../domain/donation_filter.dart';
import '../../models/app_user.dart';
import '../../models/delivery.dart';
import '../../models/enums.dart';
import '../../providers/session_provider.dart';
import '../../repositories/workflow_repository.dart';
import '../../services/image_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/domain_widgets.dart';
import '../../widgets/map_widgets.dart';
import '../general/account_screens.dart';
import '../volunteer/declined_tasks.dart';

class DeliveryProgress extends StatelessWidget {
  const DeliveryProgress(this.delivery, {super.key});
  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final d = delivery;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressSteps([
            (label: 'Volunteer requested', at: d.createdAt, done: true),
            (
              label: d.volunteerName == null
                  ? 'Volunteer assigned'
                  : 'Accepted by ${d.volunteerName}',
              at: d.acceptedAt,
              done: d.acceptedAt != null,
            ),
            (
              label: 'Food collected',
              at: d.pickedUpAt,
              done: d.pickedUpAt != null,
            ),
            (
              label: 'Delivered',
              at: d.deliveredAt,
              done: d.deliveredAt != null,
            ),
            (
              label: 'Confirmed by the NGO',
              at: d.verifiedAt,
              done: d.verifiedAt != null,
            ),
          ]),
          if (d.proofNote != null)
            InfoRow(
              Icons.sticky_note_2_outlined,
              'Delivery note',
              d.proofNote!,
            ),
          if (d.proofImageUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Gap.radius),
                child: Image.network(
                  d.proofImageUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  semanticLabel: 'Delivery proof photo',
                  errorBuilder: (_, _, _) =>
                      const Text('Photo could not be loaded'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class DeliveryDetailsScreen extends StatelessWidget {
  const DeliveryDetailsScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionProvider>().user;
    if (user == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery task'),
        actions: [
          if (user.role != UserRole.admin)
            IconButton(
              tooltip: 'Report a problem',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => context.push('/report?ref=$id'),
            ),
        ],
      ),
      body: LiveView<Delivery?>(
        stream: () => context.read<WorkflowRepository>().watchDelivery(id),
        isEmpty: (d) => d == null,
        empty: const EmptyState(
          icon: Icons.search_off,
          title: 'Task not found',
          message: 'It may have been cancelled.',
        ),
        builder: (context, delivery) {
          final d = delivery!;
          final pickup = d.pickupLocation, drop = d.dropLocation;
          return PageBody(
            children: [
              Text(
                d.donationTitle,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text('${d.quantity} ${d.unit}'),
              const SizedBox(height: Gap.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusChip(d.status.label, deliveryTone(d.status)),
              ),
              const SizedBox(height: Gap.md),
              if (pickup != null || drop != null)
                MiniMap(
                  pins: [
                    if (pickup != null)
                      MapPin(pickup, Icons.storefront, label: 'Pickup'),
                    if (drop != null)
                      MapPin(
                        drop,
                        Icons.flag,
                        label: 'Destination',
                        color: AppColors.accent,
                      ),
                  ],
                  line: [
                    if (pickup != null && drop != null) ...[pickup, drop],
                  ],
                ),
              if (pickup != null && drop != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${formatKm(distanceKm(pickup, drop))} in a straight line, not a road route.',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                ),
              const SizedBox(height: Gap.md),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(
                      Icons.storefront_outlined,
                      'Collect from ${d.restaurantName}',
                      d.pickupAddress,
                    ),
                    InfoRow(
                      Icons.flag_outlined,
                      'Deliver to ${d.ngoName}',
                      d.dropAddress,
                    ),
                    InfoRow(
                      Icons.timer_outlined,
                      'Collect before',
                      formatDateTime(d.pickupDeadline),
                    ),
                  ],
                ),
              ),
              DeliveryProgress(d),
              if (user.role == UserRole.volunteer) _VolunteerActions(d, user),
            ],
          );
        },
      ),
    );
  }
}

class _VolunteerActions extends StatelessWidget {
  const _VolunteerActions(this.d, this.user);
  final Delivery d;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<WorkflowRepository>();
    if (d.status == DeliveryStatus.open) {
      if (!user.isVerified) return VerificationNotice(user);
      if (!d.pickupDeadline.isAfter(DateTime.now())) {
        return const NoticeCard(
          icon: Icons.timer_off_outlined,
          tone: Tone.neutral,
          title: 'Too late to accept',
          message: 'The pickup deadline has passed.',
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AsyncButton(
            label: 'Accept task',
            icon: Icons.check,
            onPressed: () => repo.acceptDelivery(d, user),
          ),
          const SizedBox(height: 10),
          AsyncButton(
            label: 'Not for me',
            kind: ButtonKind.outlined,
            onPressed: () async {
              await context.read<DeclinedTasks>().decline(d.id);
              if (context.mounted) context.pop();
            },
          ),
        ],
      );
    }
    if (d.volunteerId != user.id) return const SizedBox();
    return switch (d.status) {
      DeliveryStatus.accepted => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AsyncButton(
            label: 'I have collected the food',
            icon: Icons.shopping_bag_outlined,
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Food collected?',
                message:
                    'Check that you have ${d.quantity} ${d.unit} of ${d.donationTitle}.',
                action: 'Yes, collected',
              );
              if (ok) await repo.confirmPickup(d);
            },
          ),
          const SizedBox(height: 10),
          AsyncButton(
            label: 'I cannot do this delivery',
            kind: ButtonKind.danger,
            onPressed: () async {
              final ok = await confirm(
                context,
                title: 'Give up this task?',
                message: 'Another volunteer will be able to accept it.',
                action: 'Give up task',
                danger: true,
              );
              if (ok) await repo.releaseDelivery(d);
            },
          ),
        ],
      ),
      DeliveryStatus.pickedUp => _ProofForm(d, user),
      DeliveryStatus.delivered => const NoticeCard(
        icon: Icons.hourglass_top,
        title: 'Waiting for the NGO',
        message: 'This counts as verified once they confirm the food arrived.',
      ),
      DeliveryStatus.verified => const NoticeCard(
        icon: Icons.verified,
        tone: Tone.good,
        title: 'Verified delivery',
        message: 'Thank you! This counts towards your certificate.',
      ),
      _ => const SizedBox(),
    };
  }
}

class _ProofForm extends StatefulWidget {
  const _ProofForm(this.delivery, this.user);
  final Delivery delivery;
  final AppUser user;

  @override
  State<_ProofForm> createState() => _ProofFormState();
}

class _ProofFormState extends State<_ProofForm> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  Uint8List? _photo;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final repo = context.read<WorkflowRepository>();
    final images = context.read<ImageService>();
    String? url;
    if (_photo != null) {
      try {
        url = await images.uploadPublic(
          'delivery_proofs',
          widget.user.id,
          _photo!,
        );
      } catch (_) {
        if (!mounted) return;
        final go = await confirm(
          context,
          title: 'Photo could not be uploaded',
          message: 'You can finish with your written note only.',
          action: 'Finish without photo',
        );
        if (!go) return;
      }
    }
    await repo.completeDelivery(
      widget.delivery,
      proofNote: _note.text.trim(),
      proofImageUrl: url,
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Finish delivery'),
        AppField(
          controller: _note,
          label: 'Who received the food?',
          hint: 'For example: handed to Sara at the front desk',
          lines: 3,
          validator: Validators.length('Delivery note', min: 3, max: 500),
        ),
        PhotoPicker(
          bytes: _photo,
          onChanged: (b) => setState(() => _photo = b),
        ),
        const SizedBox(height: Gap.md),
        AsyncButton(
          label: 'Mark as delivered',
          icon: Icons.done_all,
          onPressed: _submit,
        ),
      ],
    ),
  );
}
