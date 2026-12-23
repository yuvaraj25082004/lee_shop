import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/format/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/price_text.dart';
import '../../data/models/work_booking_model.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/worker_booking_action.dart';
import '../../domain/worker_booking_status.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/booking_payment_card.dart';

/// Booking detail and lifecycle actions for a customer or assigned worker.
///
/// Reads a single `work_bookings` row through RLS and applies only the
/// transitions allowed by the database guard trigger:
/// customer cancels pending; worker accepts/rejects pending, starts accepted
/// work and completes in-progress work. Booking details and price snapshots
/// are server-owned and cannot be edited here.
class BookingDetailScreen extends ConsumerStatefulWidget {
  const BookingDetailScreen({super.key, required this.bookingId});

  final String bookingId;

  @override
  ConsumerState<BookingDetailScreen> createState() =>
      _BookingDetailScreenState();
}

class _BookingDetailScreenState extends ConsumerState<BookingDetailScreen> {
  String? _busyAction;
  String? _actionError;
  bool _acting = false;

  bool get _busy => _acting || _busyAction != null;

  Future<void> _refresh() async {
    ref.invalidate(workBookingProvider(widget.bookingId));
    ref.invalidate(workPaymentProvider(widget.bookingId));
  }

  Future<void> _runAction(
    WorkBookingModel booking,
    WorkerBookingAction action, {
    String? reason,
  }) async {
    if (_busy) return;
    final String actionKey = switch (action) {
      WorkerBookingAction.accept => 'accept',
      WorkerBookingAction.reject => 'reject',
      WorkerBookingAction.start => 'start',
      WorkerBookingAction.complete => 'complete',
      WorkerBookingAction.cancel => 'cancel',
    };
    setState(() {
      _acting = true;
      _busyAction = actionKey;
      _actionError = null;
    });

    final WorkBookingModel? updated = await ref
        .read(workerBookingControllerProvider.notifier)
        .applyAction(bookingId: booking.id, action: action, reason: reason);
    if (!mounted) return;
    setState(() {
      _acting = false;
      _busyAction = null;
    });

    if (updated == null) {
      final Object? error = ref.read(workerBookingControllerProvider).error;
      setState(() {
        _actionError = error == null
            ? 'Something went wrong. Please try again.'
            : mapError(error).userMessage;
      });
      return;
    }

    final String message = switch (action) {
      WorkerBookingAction.accept => 'Booking accepted.',
      WorkerBookingAction.reject => 'Booking rejected.',
      WorkerBookingAction.start => 'Work started.',
      WorkerBookingAction.complete => 'Work marked as completed.',
      WorkerBookingAction.cancel => 'Booking cancelled.',
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onAccept(WorkBookingModel booking) {
    return _runAction(booking, WorkerBookingAction.accept);
  }

  Future<void> _onStart(WorkBookingModel booking) {
    return _runAction(booking, WorkerBookingAction.start);
  }

  Future<void> _onReject(WorkBookingModel booking) async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectBookingDialog(),
    );
    if (!mounted || reason == null) return;
    await _runAction(booking, WorkerBookingAction.reject, reason: reason);
  }

  Future<void> _onComplete(WorkBookingModel booking) async {
    final bool confirmed = await _confirmDialog(
      title: 'Mark work as completed?',
      message:
          'Confirm the work is finished. This closes the booking and '
          'cannot be undone from the app.',
      confirmLabel: 'Mark completed',
      cancelLabel: 'Not yet',
      confirmKey: const Key('booking_complete_confirm'),
    );
    if (!mounted || !confirmed) return;
    await _runAction(booking, WorkerBookingAction.complete);
  }

  Future<void> _onCancel(WorkBookingModel booking) async {
    final bool confirmed = await _confirmDialog(
      title: 'Cancel booking?',
      message:
          'This hire request will be cancelled. The worker will no longer '
          'receive this request.',
      confirmLabel: 'Cancel booking',
      cancelLabel: 'Keep booking',
      confirmKey: const Key('booking_cancel_confirm'),
    );
    if (!mounted || !confirmed) return;
    await _runAction(booking, WorkerBookingAction.cancel);
  }

  Future<bool> _confirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    required Key confirmKey,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelLabel),
          ),
          TextButton(
            key: confirmKey,
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return const Scaffold(
        appBar: _BookingAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _BookingAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to view this booking.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final AsyncValue<WorkBookingModel?> bookingState = ref.watch(
      workBookingProvider(widget.bookingId),
    );
    return Scaffold(
      appBar: _BookingAppBar(onRefresh: _busy ? null : _refresh),
      body: bookingState.when(
        loading: () => const LoadingView(message: 'Loading booking...'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          key: const Key('booking_detail_error'),
          title: 'Could not load booking',
          message: mapError(error, stackTrace: stackTrace).userMessage,
          onRetry: _refresh,
        ),
        data: (WorkBookingModel? booking) {
          if (booking == null) {
            return EmptyState(
              key: const Key('booking_not_found'),
              icon: Icons.event_busy_outlined,
              title: 'Booking not found',
              message:
                  'This booking does not exist or you do not have access '
                  'to it.',
              action: AppButton(
                label: 'Go back',
                icon: Icons.arrow_back,
                variant: AppButtonVariant.outlined,
                expand: false,
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(AppRoutes.workHireFindWorkers);
                  }
                },
              ),
            );
          }
          return _buildBody(context, booking, repo.currentUserId);
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WorkBookingModel booking,
    String? currentUserId,
  ) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final DateFormat dateFormat = DateFormat('d MMM yyyy');
    final String? reason = booking.statusReason?.trim();
    final bool customer = booking.isCustomer(currentUserId);
    final bool worker = booking.isWorker(currentUserId);
    final String? instructions = booking.additionalInstructions?.trim();
    final String duration =
        '${booking.numberOfDays} '
        '${booking.numberOfDays == 1 ? 'day' : 'days'}';

    final bool canCancel = booking.canCustomerCancel(currentUserId);
    final bool canAccept = booking.canWorkerAccept(currentUserId);
    final bool canReject = booking.canWorkerReject(currentUserId);
    final bool canStart = booking.canWorkerStart(currentUserId);
    final bool canComplete = booking.canWorkerComplete(currentUserId);
    final bool hasActions =
        canCancel || canAccept || canReject || canStart || canComplete;

    String? hint;
    if (!hasActions) {
      if (booking.status == WorkerBookingStatus.pending && customer) {
        hint = 'Waiting for the worker to accept or reject your request.';
      } else if (booking.status == WorkerBookingStatus.accepted && customer) {
        hint = 'The worker will start the work on the scheduled date.';
      } else if (booking.status == WorkerBookingStatus.pending && worker) {
        hint = 'Respond to this request from the actions below.';
      } else if (booking.status.isTerminal) {
        hint = 'No further actions are available for this booking.';
      }
    }

    return ListView(
      key: const Key('booking_detail_body'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: <Widget>[
        Card(
          key: const Key('booking_status_card'),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text('Booking status', style: text.titleMedium),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _BookingStatusBadge(
                      key: const Key('booking_status_label'),
                      status: booking.status,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(booking.status.description, style: text.bodyMedium),
                if (reason != null && reason.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Container(
                    key: const Key('booking_status_reason'),
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Reason', style: text.labelLarge),
                        const SizedBox(height: AppSpacing.xs),
                        Text(reason, style: text.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Worker and work', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                _DetailRow(label: 'Worker', value: booking.workerName),
                _DetailRow(
                  label: 'Primary skill',
                  value: booking.workerPrimarySkill,
                ),
                _DetailRow(label: 'Requested by', value: booking.customerName),
                _DetailRow(
                  label: 'Work date',
                  value: dateFormat.format(booking.workDate),
                ),
                _DetailRow(label: 'Duration', value: duration),
                _DetailRow(label: 'Work location', value: booking.workLocation),
                _DetailRow(
                  label: 'Contact number',
                  value: booking.contactNumber,
                ),
                _DetailRow(
                  label: 'Payment method',
                  value: booking.paymentMethod.label,
                ),
                _DetailRow(
                  label: 'Daily salary',
                  value: '${Money.formatPaise(booking.dailySalaryPaise)} / day',
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 124,
                        child: Text(
                          'Estimated total',
                          style: text.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Expanded(
                        child: PriceText(
                          booking.estimatedTotalPaise,
                          key: const Key('booking_total'),
                          style: text.titleMedium?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        BookingPaymentCard(bookingId: booking.id, currentUserId: currentUserId),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Work description', style: text.titleMedium),
                const SizedBox(height: AppSpacing.sm),
                Text(booking.workDescription, style: text.bodyMedium),
              ],
            ),
          ),
        ),
        if (instructions != null && instructions.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Additional instructions', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(instructions, style: text.bodyMedium),
                ],
              ),
            ),
          ),
        ],
        if (hasActions || _actionError != null) ...<Widget>[
          const SizedBox(height: AppSpacing.lg),
          Card(
            key: const Key('booking_actions_card'),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Actions', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  if (canCancel)
                    AppButton(
                      key: const Key('booking_action_cancel'),
                      label: 'Cancel booking',
                      icon: Icons.cancel_outlined,
                      variant: AppButtonVariant.outlined,
                      isLoading: _busyAction == 'cancel',
                      onPressed: _busy ? null : () => _onCancel(booking),
                    ),
                  if (canAccept)
                    AppButton(
                      key: const Key('booking_action_accept'),
                      label: 'Accept request',
                      icon: Icons.check_circle_outline,
                      isLoading: _busyAction == 'accept',
                      onPressed: _busy ? null : () => _onAccept(booking),
                    ),
                  if (canAccept && canReject)
                    const SizedBox(height: AppSpacing.sm),
                  if (canReject)
                    AppButton(
                      key: const Key('booking_action_reject'),
                      label: 'Reject request',
                      icon: Icons.close_outlined,
                      variant: AppButtonVariant.outlined,
                      isLoading: _busyAction == 'reject',
                      onPressed: _busy ? null : () => _onReject(booking),
                    ),
                  if (canStart)
                    AppButton(
                      key: const Key('booking_action_start'),
                      label: 'Start work',
                      icon: Icons.play_arrow_outlined,
                      isLoading: _busyAction == 'start',
                      onPressed: _busy ? null : () => _onStart(booking),
                    ),
                  if (canComplete)
                    AppButton(
                      key: const Key('booking_action_complete'),
                      label: 'Mark as completed',
                      icon: Icons.task_alt_outlined,
                      isLoading: _busyAction == 'complete',
                      onPressed: _busy ? null : () => _onComplete(booking),
                    ),
                  if (_actionError != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      _actionError!,
                      key: const Key('booking_action_error'),
                      style: text.bodyMedium?.copyWith(color: colors.error),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ] else if (hint != null) ...<Widget>[
          const SizedBox(height: AppSpacing.md),
          Text(
            hint,
            key: const Key('booking_no_actions_hint'),
            style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
      ],
    );
  }
}

class _BookingAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _BookingAppBar({this.onRefresh});

  final VoidCallback? onRefresh;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Booking Details'),
      actions: <Widget>[
        if (onRefresh != null)
          IconButton(
            key: const Key('booking_refresh_button'),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: onRefresh,
          ),
      ],
    );
  }
}

class _BookingStatusBadge extends StatelessWidget {
  const _BookingStatusBadge({super.key, required this.status});

  final WorkerBookingStatus status;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (Color background, Color foreground) = switch (status) {
      WorkerBookingStatus.pending => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      WorkerBookingStatus.accepted || WorkerBookingStatus.inProgress => (
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      WorkerBookingStatus.completed => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
      WorkerBookingStatus.rejected || WorkerBookingStatus.cancelled => (
        colors.errorContainer,
        colors.onErrorContainer,
      ),
      WorkerBookingStatus.unknown => (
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
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _RejectBookingDialog extends StatefulWidget {
  const _RejectBookingDialog();

  @override
  State<_RejectBookingDialog> createState() => _RejectBookingDialogState();
}

class _RejectBookingDialogState extends State<_RejectBookingDialog> {
  final TextEditingController _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final String reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Enter a reason for rejecting this request.');
      return;
    }
    if (reason.length > 500) {
      setState(() => _error = 'Use 500 characters or fewer for the reason.');
      return;
    }
    Navigator.of(context).pop(reason);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reject request?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('Tell the customer why you cannot take this work.'),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('booking_reject_reason'),
            controller: _reason,
            autofocus: true,
            maxLines: 3,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            decoration: InputDecoration(
              labelText: 'Reason',
              hintText: 'e.g. Already booked on this date',
              errorText: _error,
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep request'),
        ),
        TextButton(
          key: const Key('booking_reject_confirm'),
          onPressed: _submit,
          child: const Text('Reject request'),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 124,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: text.bodyMedium)),
        ],
      ),
    );
  }
}
