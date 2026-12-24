import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/format/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/price_text.dart';
import '../../data/models/work_payment_model.dart';
import '../../domain/worker_payment_method.dart';
import '../../domain/worker_payment_status.dart';
import '../providers/worker_hiring_providers.dart';

/// Payment summary and worker receipt confirmation for a booking.
///
/// Reads the booking's single `work_payments` row through RLS. Only the
/// assigned worker can mark a pending payment as received; the database trigger
/// owns the transition, receipt metadata and immutable payment facts.
class BookingPaymentCard extends ConsumerStatefulWidget {
  const BookingPaymentCard({
    super.key,
    required this.bookingId,
    required this.currentUserId,
  });

  final String bookingId;
  final String? currentUserId;

  @override
  ConsumerState<BookingPaymentCard> createState() => _BookingPaymentCardState();
}

class _BookingPaymentCardState extends ConsumerState<BookingPaymentCard> {
  String? _actionError;
  bool _marking = false;

  bool get _busy => _marking;

  void _refresh() {
    if (_busy) return;
    setState(() => _actionError = null);
    ref.invalidate(workPaymentProvider(widget.bookingId));
  }

  Future<void> _onMarkReceived(WorkPaymentModel payment) async {
    if (_busy) return;
    final String? details = await showDialog<String>(
      context: context,
      builder: (_) => _PaymentReceivedDialog(payment: payment),
    );
    if (!mounted || details == null) return;

    setState(() {
      _marking = true;
      _actionError = null;
    });
    final WorkPaymentModel? updated = await ref
        .read(workerPaymentControllerProvider.notifier)
        .markReceived(
          bookingId: widget.bookingId,
          confirmationDetails: details.isEmpty ? null : details,
        );
    if (!mounted) return;
    setState(() => _marking = false);

    if (updated == null) {
      final Object? error = ref.read(workerPaymentControllerProvider).error;
      setState(() {
        _actionError = error == null
            ? 'Something went wrong. Please try again.'
            : mapError(error).userMessage;
      });
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Payment marked as received.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<WorkPaymentModel?> paymentState = ref.watch(
      workPaymentProvider(widget.bookingId),
    );
    return Card(
      key: const Key('booking_payment_card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: paymentState.when(
          loading: () => _buildLoading(context),
          error: (Object error, StackTrace stackTrace) =>
              _buildError(context, error, stackTrace),
          data: (WorkPaymentModel? payment) {
            if (payment == null) return _buildMissing(context);
            return _buildLoaded(context, payment);
          },
        ),
      ),
    );
  }

  Widget _buildLoading(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Payment', style: text.titleMedium),
        const SizedBox(height: AppSpacing.lg),
        const SizedBox(
          height: 48,
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
    );
  }

  Widget _buildError(
    BuildContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Payment', style: text.titleMedium),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Could not load payment details',
          key: const Key('payment_load_error_title'),
          style: text.titleSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          mapError(error, stackTrace: stackTrace).userMessage,
          key: const Key('payment_load_error'),
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          key: const Key('payment_retry'),
          label: 'Try again',
          icon: Icons.refresh,
          variant: AppButtonVariant.outlined,
          expand: false,
          onPressed: _refresh,
        ),
      ],
    );
  }

  Widget _buildMissing(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Payment', style: text.titleMedium),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Payment details unavailable',
          key: const Key('payment_missing_title'),
          style: text.titleSmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'No payment record was found for this booking. Refresh to try again.',
          key: const Key('payment_missing'),
          style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: AppSpacing.md),
        AppButton(
          key: const Key('payment_retry'),
          label: 'Try again',
          icon: Icons.refresh,
          variant: AppButtonVariant.outlined,
          expand: false,
          onPressed: _refresh,
        ),
      ],
    );
  }

  Widget _buildLoaded(BuildContext context, WorkPaymentModel payment) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final String details = payment.confirmationDetails?.trim() ?? '';
    final bool pending = payment.status == WorkerPaymentStatus.pending;
    final bool received = payment.status == WorkerPaymentStatus.received;
    final bool canMark = payment.canWorkerMarkReceived(widget.currentUserId);
    final String methodText = switch (payment.paymentMethod) {
      WorkerPaymentMethod.cash => 'Cash payment',
      WorkerPaymentMethod.upi => 'UPI payment',
      WorkerPaymentMethod.unknown => 'Unknown payment method',
    };
    final String description = pending
        ? _pendingDescription(payment)
        : payment.status.description;
    final String? pendingHelp = pending ? _pendingHelp(payment) : null;
    final DateTime? receivedAt = payment.receivedAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(child: Text('Payment', style: text.titleMedium)),
            const SizedBox(width: AppSpacing.sm),
            _PaymentStatusBadge(
              key: const Key('payment_status'),
              status: payment.status,
            ),
            const SizedBox(width: AppSpacing.xs),
            SizedBox(
              width: 32,
              height: 32,
              child: IconButton(
                key: const Key('payment_refresh_button'),
                padding: EdgeInsets.zero,
                iconSize: 20,
                tooltip: 'Refresh payment',
                icon: const Icon(Icons.refresh),
                onPressed: _busy ? null : _refresh,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          description,
          key: const Key('payment_status_description'),
          style: text.bodyMedium,
        ),
        if (pendingHelp != null) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Icon(
                  payment.paymentMethod == WorkerPaymentMethod.upi
                      ? Icons.qr_code_2_outlined
                      : Icons.payments_outlined,
                  size: 18,
                  color: colors.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    pendingHelp,
                    key: const Key('payment_help_note'),
                    style: text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const Divider(height: 1),
        const SizedBox(height: AppSpacing.sm),
        _PaymentInfoRow(
          label: 'Amount',
          child: PriceText(
            payment.amountPaise,
            key: const Key('payment_amount'),
            style: text.titleMedium?.copyWith(color: colors.primary),
          ),
        ),
        _PaymentInfoRow(
          label: 'Method',
          child: Text(
            methodText,
            key: const Key('payment_method'),
            style: text.bodyMedium,
          ),
        ),
        if (received && receivedAt != null)
          _PaymentInfoRow(
            label: 'Received on',
            child: Text(
              DateFormat('d MMM yyyy, h:mm a').format(receivedAt.toLocal()),
              key: const Key('payment_received_at'),
              style: text.bodyMedium,
            ),
          ),
        if (received && details.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.sm),
          Container(
            key: const Key('payment_confirmation_details'),
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  payment.paymentMethod == WorkerPaymentMethod.upi
                      ? 'UPI reference'
                      : 'Payment note',
                  style: text.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(details, style: text.bodyMedium),
              ],
            ),
          ),
        ],
        if (canMark) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('payment_mark_received'),
            label: 'Mark payment received',
            icon: Icons.check_circle_outline,
            isLoading: _marking,
            onPressed: _busy ? null : () => _onMarkReceived(payment),
          ),
        ],
        if (_actionError != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(
            _actionError!,
            key: const Key('payment_action_error'),
            style: text.bodyMedium?.copyWith(color: colors.error),
          ),
        ],
      ],
    );
  }

  String _pendingDescription(WorkPaymentModel payment) {
    if (payment.isWorker(widget.currentUserId)) {
      return 'Confirm once you have received the full amount. This cannot be '
          'undone from the app.';
    }
    if (payment.isCustomer(widget.currentUserId)) {
      final String methodCopy = switch (payment.paymentMethod) {
        WorkerPaymentMethod.cash => 'Pay the worker in cash.',
        WorkerPaymentMethod.upi => 'Pay the worker by UPI.',
        WorkerPaymentMethod.unknown => 'Payment method not recognised.',
      };
      return '$methodCopy The worker will mark it as received once paid.';
    }
    return WorkerPaymentStatus.pending.description;
  }

  String? _pendingHelp(WorkPaymentModel payment) {
    if (payment.isWorker(widget.currentUserId)) {
      return 'Only mark this as received after confirming the full amount. '
          'Receipt facts cannot be changed later.';
    }
    if (payment.isCustomer(widget.currentUserId)) {
      return switch (payment.paymentMethod) {
        WorkerPaymentMethod.cash =>
          'Hand the cash to the worker directly. They record receipt in the '
              'app after you pay.',
        WorkerPaymentMethod.upi =>
          'Send the payment to the worker by UPI. Keep your transaction '
              'reference until they record receipt.',
        WorkerPaymentMethod.unknown => null,
      };
    }
    return null;
  }
}

class _PaymentStatusBadge extends StatelessWidget {
  const _PaymentStatusBadge({super.key, required this.status});

  final WorkerPaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (
      IconData icon,
      Color background,
      Color foreground,
    ) = switch (status) {
      WorkerPaymentStatus.pending => (
        Icons.hourglass_top_outlined,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      WorkerPaymentStatus.received => (
        Icons.check_circle_outline,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      WorkerPaymentStatus.unknown => (
        Icons.help_outline,
        colors.surfaceContainerHighest,
        colors.onSurfaceVariant,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: AppSpacing.xs),
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

class _PaymentInfoRow extends StatelessWidget {
  const _PaymentInfoRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _PaymentReceivedDialog extends StatefulWidget {
  const _PaymentReceivedDialog({required this.payment});

  final WorkPaymentModel payment;

  @override
  State<_PaymentReceivedDialog> createState() => _PaymentReceivedDialogState();
}

class _PaymentReceivedDialogState extends State<_PaymentReceivedDialog> {
  final TextEditingController _details = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  bool get _isUpi => widget.payment.paymentMethod == WorkerPaymentMethod.upi;

  String get _methodCopy => switch (widget.payment.paymentMethod) {
    WorkerPaymentMethod.cash => 'cash',
    WorkerPaymentMethod.upi => 'UPI',
    WorkerPaymentMethod.unknown => 'the selected method',
  };

  void _submit() {
    final String details = _details.text.trim();
    if (details.length > 500) {
      setState(
        () => _error = 'Use 500 characters or fewer for the payment note.',
      );
      return;
    }
    Navigator.of(context).pop(details);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark payment received?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Confirm you received ${Money.formatPaise(widget.payment.amountPaise)} '
              'by $_methodCopy. This cannot be undone from the app.',
              key: const Key('payment_confirm_summary'),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              key: const Key('payment_details_input'),
              controller: _details,
              autofocus: true,
              maxLines: 2,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              decoration: InputDecoration(
                labelText: _isUpi
                    ? 'UPI reference (optional)'
                    : 'Payment note (optional)',
                hintText: _isUpi
                    ? 'e.g. UTR or transaction ID'
                    : 'e.g. Cash received in full',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          key: const Key('payment_confirm_cancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Not yet'),
        ),
        TextButton(
          key: const Key('payment_confirm_received'),
          onPressed: _submit,
          child: const Text('Mark received'),
        ),
      ],
    );
  }
}
