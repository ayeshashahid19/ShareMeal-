import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/errors.dart';

/// Scrollable page body, centred on wide screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.padding = Gap.page});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(padding: padding, children: children),
      ),
    ),
  );
}

/// Shows live data with consistent loading, error and empty states.
///
/// The stream is opened once and kept while the widget lives. Give it a new
/// [key] to load something else.
class LiveView<T> extends StatefulWidget {
  const LiveView({
    super.key,
    required this.stream,
    required this.builder,
    this.isEmpty,
    this.empty,
    this.compact = false,
  });

  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final bool Function(T data)? isEmpty;
  final Widget? empty;

  /// Smaller placeholders for use inside a page.
  final bool compact;

  @override
  State<LiveView<T>> createState() => _LiveViewState<T>();
}

class _LiveViewState<T> extends State<LiveView<T>> {
  late Stream<T> _stream = widget.stream();

  @override
  Widget build(BuildContext context) => StreamBuilder<T>(
    stream: _stream,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ErrorView(
          message: friendlyError(snapshot.error!),
          onRetry: () => setState(() => _stream = widget.stream()),
        );
      }
      if (snapshot.connectionState == ConnectionState.waiting) {
        return Padding(
          padding: EdgeInsets.all(widget.compact ? Gap.lg : Gap.xl * 2),
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      final data = snapshot.data as T;
      if (widget.empty != null && (widget.isEmpty?.call(data) ?? false)) {
        return widget.empty!;
      }
      return widget.builder(context, data);
    },
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(Gap.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.primarySoft,
            child: Icon(icon, size: 32, color: AppColors.primary),
          ),
          const SizedBox(height: Gap.md),
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Gap.xs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted),
          ),
          if (action != null) ...[const SizedBox(height: Gap.md), action!],
        ],
      ),
    ),
  );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
    icon: Icons.cloud_off_outlined,
    title: 'Could not load this',
    message: message,
    action: onRetry == null
        ? null
        : OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
  );
}

enum Tone { good, waiting, info, bad, neutral }

extension ToneColors on Tone {
  Color get foreground => switch (this) {
    Tone.good => AppColors.primary,
    Tone.waiting => const Color(0xFF8A5209),
    Tone.info => AppColors.info,
    Tone.bad => AppColors.danger,
    Tone.neutral => AppColors.textMuted,
  };
  Color get background => switch (this) {
    Tone.good => AppColors.primarySoft,
    Tone.waiting => AppColors.accentSoft,
    Tone.info => AppColors.infoSoft,
    Tone.bad => AppColors.dangerSoft,
    Tone.neutral => const Color(0xFFEDF0ED),
  };
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.tone, {super.key});
  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: tone.foreground,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.actionLabel, this.onAction});
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.lg, bottom: Gap.sm),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (actionLabel != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    ),
  );
}

/// A bordered card with standard padding.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.color});
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Card(
      color: color,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(Gap.md), child: child),
      ),
    ),
  );
}

class Stat {
  const Stat(this.label, this.value, this.icon, {this.onTap});
  final String label;
  final String value;
  final IconData icon;
  final VoidCallback? onTap;
}

/// Two statistics per row; grows with large text sizes.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key});
  final List<Stat> stats;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < stats.length; i += 2)
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _StatCard(stats[i])),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < stats.length
                    ? _StatCard(stats[i + 1])
                    : const SizedBox(),
              ),
            ],
          ),
        ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard(this.stat);
  final Stat stat;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: stat.onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(stat.icon, color: AppColors.primary, size: 22),
        const SizedBox(height: Gap.sm),
        Text(stat.value, style: Theme.of(context).textTheme.titleLarge),
        Text(stat.label, style: const TextStyle(color: AppColors.textMuted)),
      ],
    ),
  );
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.icon, this.label, this.value, {super.key});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              Text(value.isEmpty ? 'Not provided' : value),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A coloured message box, for example "verification needed".
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = Tone.waiting,
    this.action,
  });
  final IconData icon;
  final String title;
  final String message;
  final Tone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppCard(
    color: tone.background,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone.foreground),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(message),
              if (action != null) ...[const SizedBox(height: 10), action!],
            ],
          ),
        ),
      ],
    ),
  );
}

enum ButtonKind { filled, outlined, danger }

/// Runs an async action, shows progress, ignores repeated taps and reports
/// errors in a snack bar.
class AsyncButton extends StatefulWidget {
  const AsyncButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = ButtonKind.filled,
  });
  final String label;
  final Future<void> Function()? onPressed;
  final IconData? icon;
  final ButtonKind kind;

  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onPressed!();
    } catch (e, stack) {
      debugPrint('Action "${widget.label}" failed: $e\n$stack');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(friendlyError(e)),
            backgroundColor: AppColors.danger,
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onPressed = _busy || widget.onPressed == null ? null : _run;
    final child = _busy
        ? const SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(widget.label, textAlign: TextAlign.center)),
            ],
          );
    return switch (widget.kind) {
      ButtonKind.filled => FilledButton(onPressed: onPressed, child: child),
      ButtonKind.outlined => OutlinedButton(onPressed: onPressed, child: child),
      ButtonKind.danger => OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
        child: child,
      ),
    };
  }
}

class AppField extends StatelessWidget {
  const AppField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.validator,
    this.keyboard,
    this.lines = 1,
    this.obscure = false,
    this.suffix,
    this.capital = TextCapitalization.sentences,
    this.autofill,
    this.enabled = true,
  });
  final TextEditingController controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final String? Function(String?)? validator;
  final TextInputType? keyboard;
  final int lines;
  final bool obscure;
  final Widget? suffix;
  final TextCapitalization capital;
  final String? autofill;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboard,
      maxLines: obscure ? 1 : lines,
      minLines: lines > 1 ? 2 : 1,
      obscureText: obscure,
      enabled: enabled,
      textCapitalization: capital,
      autofillHints: autofill == null ? null : [autofill!],
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon),
        suffixIcon: suffix,
      ),
    ),
  );
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 42),
              backgroundColor: danger ? AppColors.danger : null,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

/// Asks for a short text. Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  int min = 0,
}) => showDialog<String>(
  context: context,
  builder: (_) =>
      _TextDialog(title: title, label: label, action: action, min: min),
);

class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.label,
    required this.action,
    required this.min,
  });
  final String title;
  final String label;
  final String action;
  final int min;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _text = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _text,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: widget.label),
        validator: (v) => (v ?? '').trim().length < widget.min
            ? 'Enter at least ${widget.min} characters'
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(minimumSize: const Size(64, 42)),
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _text.text.trim());
          }
        },
        child: Text(widget.action),
      ),
    ],
  );
}
