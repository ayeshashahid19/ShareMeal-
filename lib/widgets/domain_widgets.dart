import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../models/app_user.dart';
import '../models/delivery.dart';
import '../models/donation.dart';
import '../models/donation_request.dart';
import '../models/enums.dart';
import '../models/records.dart';
import '../providers/session_provider.dart';
import '../repositories/notification_repository.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';

IconData categoryIcon(String category) => switch (category) {
  'Cooked meals' => Icons.rice_bowl_outlined,
  'Bakery' => Icons.bakery_dining_outlined,
  'Fruit & vegetables' => Icons.eco_outlined,
  'Dairy' => Icons.egg_outlined,
  'Packaged food' => Icons.inventory_2_outlined,
  'Drinks' => Icons.local_cafe_outlined,
  _ => Icons.restaurant_outlined,
};

Tone donationTone(DonationStatus s) => switch (s) {
  DonationStatus.available => Tone.good,
  DonationStatus.reserved => Tone.info,
  DonationStatus.closed => Tone.neutral,
  DonationStatus.completed => Tone.good,
};

Tone requestTone(RequestStatus s) => switch (s) {
  RequestStatus.pending => Tone.waiting,
  RequestStatus.approved || RequestStatus.completed => Tone.good,
  RequestStatus.scheduled || RequestStatus.delivery => Tone.info,
  RequestStatus.rejected => Tone.bad,
  RequestStatus.cancelled => Tone.neutral,
};

Tone deliveryTone(DeliveryStatus s) => switch (s) {
  DeliveryStatus.open || DeliveryStatus.delivered => Tone.waiting,
  DeliveryStatus.accepted || DeliveryStatus.pickedUp => Tone.info,
  DeliveryStatus.verified => Tone.good,
  DeliveryStatus.cancelled => Tone.neutral,
};

Tone verificationTone(VerificationStatus s) => switch (s) {
  VerificationStatus.verified => Tone.good,
  VerificationStatus.pending => Tone.waiting,
  VerificationStatus.rejected => Tone.bad,
  VerificationStatus.unsubmitted => Tone.neutral,
};

/// Donation photo, or a category icon when there is none.
class FoodImage extends StatelessWidget {
  const FoodImage(this.donation, {super.key, this.size, this.height});
  final Donation donation;
  final double? size;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size ?? double.infinity,
      height: size ?? height,
      color: AppColors.primarySoft,
      child: Icon(
        categoryIcon(donation.category),
        color: AppColors.primary,
        size: size == null ? 64 : size! * 0.42,
      ),
    );
    final url = donation.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Gap.radius),
      child: url == null
          ? fallback
          : Image.network(
              url,
              width: size ?? double.infinity,
              height: size ?? height,
              fit: BoxFit.cover,
              cacheWidth: size == null ? 1000 : 240,
              semanticLabel: donation.title,
              errorBuilder: (_, _, _) => fallback,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : fallback,
            ),
    );
  }
}

class DonationCard extends StatelessWidget {
  const DonationCard(this.donation, {super.key, this.distance});
  final Donation donation;
  final double? distance;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final d = donation;
    final expired = d.status == DonationStatus.available && d.isExpired(now);
    return AppCard(
      onTap: () => context.push('/donation/${d.id}'),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FoodImage(d, size: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  d.restaurantName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  '${d.availableQuantity} of ${d.totalQuantity} ${d.unit} left'
                  '${distance == null ? '' : '  ·  ${formatKm(distance!)}'}',
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    expired
                        ? const StatusChip('Deadline passed', Tone.neutral)
                        : StatusChip(d.status.label, donationTone(d.status)),
                    if (d.isRequestable(now))
                      StatusChip(
                        'Ends ${timeLeft(d.pickupDeadline, now)}',
                        d.pickupDeadline.difference(now).inHours < 2
                            ? Tone.waiting
                            : Tone.neutral,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RequestCard extends StatelessWidget {
  const RequestCard(this.request, {super.key, required this.viewerIsNgo});
  final DonationRequest request;
  final bool viewerIsNgo;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => context.push('/request/${request.id}'),
    child: _TitledSummary(
      title: request.donationTitle,
      lines: [
        '${request.quantity} ${request.unit}  ·  '
            '${viewerIsNgo ? request.restaurantName : request.ngoName}',
        'Requested ${formatDateTime(request.createdAt)}',
      ],
      chip: StatusChip(request.status.label, requestTone(request.status)),
    ),
  );
}

class DeliveryCard extends StatelessWidget {
  const DeliveryCard(this.delivery, {super.key, this.distance});
  final Delivery delivery;
  final double? distance;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => context.push('/delivery/${delivery.id}'),
    child: _TitledSummary(
      title: delivery.donationTitle,
      lines: [
        '${delivery.quantity} ${delivery.unit}'
            '${distance == null ? '' : '  ·  ${formatKm(distance!)} to pickup'}',
        'From ${delivery.restaurantName}',
        'To ${delivery.ngoName}',
      ],
      chip: StatusChip(delivery.status.label, deliveryTone(delivery.status)),
    ),
  );
}

class _TitledSummary extends StatelessWidget {
  const _TitledSummary({
    required this.title,
    required this.lines,
    required this.chip,
  });
  final String title;
  final List<String> lines;
  final Widget chip;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 2),
            for (final line in lines)
              Text(line, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 8),
            chip,
          ],
        ),
      ),
      const Icon(Icons.chevron_right, color: AppColors.textMuted),
    ],
  );
}

/// Bell with the number of unread notifications.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    final id = context.select<SessionProvider, String?>((s) => s.user?.id);
    if (id == null) return const SizedBox();
    return _BellCount(key: ValueKey(id), userId: id);
  }
}

class _BellCount extends StatefulWidget {
  const _BellCount({super.key, required this.userId});
  final String userId;

  @override
  State<_BellCount> createState() => _BellCountState();
}

class _BellCountState extends State<_BellCount> {
  late final Stream<List<AppNotification>> _stream = context
      .read<NotificationRepository>()
      .watch(widget.userId);

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _stream,
    builder: (context, snapshot) {
      final unread = (snapshot.data ?? []).where((n) => !n.read).length;
      return IconButton(
        tooltip: unread == 0 ? 'Notifications' : '$unread new notifications',
        onPressed: () => context.push('/notifications'),
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 9 ? '9+' : '$unread'),
          child: const Icon(Icons.notifications_outlined),
        ),
      );
    },
  );
}

/// Explains what is missing until an account is verified.
class VerificationNotice extends StatelessWidget {
  const VerificationNotice(this.user, {super.key});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final action = FilledButton(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 42)),
      onPressed: () => context.push('/verification'),
      child: const Text('Verify account'),
    );
    return switch (user.verificationStatus) {
      VerificationStatus.verified => const SizedBox(),
      VerificationStatus.pending => const NoticeCard(
        icon: Icons.hourglass_top,
        title: 'Verification under review',
        message: 'An admin is checking your details. You can look around now.',
      ),
      VerificationStatus.rejected => NoticeCard(
        icon: Icons.error_outline,
        tone: Tone.bad,
        title: 'Verification not approved',
        message: user.verificationNote ?? 'Update your details and try again.',
        action: action,
      ),
      VerificationStatus.unsubmitted => NoticeCard(
        icon: Icons.verified_user_outlined,
        title: 'Verify your account',
        message: switch (user.role) {
          UserRole.restaurant => 'You need this before publishing donations.',
          UserRole.ngo => 'You need this before requesting food.',
          _ => 'You need this before accepting deliveries.',
        },
        action: action,
      ),
    };
  }
}

/// Vertical progress list used for requests and deliveries.
class ProgressSteps extends StatelessWidget {
  const ProgressSteps(this.steps, {super.key});

  /// Label, and when it happened. Done steps come first.
  final List<({String label, DateTime? at, bool done})> steps;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final (i, s) in steps.indexed)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Icon(
                    s.done ? Icons.check_circle : Icons.circle_outlined,
                    size: 22,
                    color: s.done ? AppColors.primary : AppColors.border,
                  ),
                  if (i < steps.length - 1)
                    Expanded(
                      child: Container(
                        width: 2,
                        color: s.done ? AppColors.primary : AppColors.border,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(
                    s.at == null
                        ? s.label
                        : '${s.label}\n${formatDateTime(s.at)}',
                    style: TextStyle(
                      color: s.done ? AppColors.text : AppColors.textMuted,
                      fontWeight: s.done ? FontWeight.w600 : null,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
