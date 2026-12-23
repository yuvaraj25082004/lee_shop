import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/format/money.dart';
import '../../data/models/work_booking_list_item.dart';
import '../../domain/worker_payment_method.dart';
import '../../domain/worker_payment_status.dart';
import 'booking_status_badge.dart';

/// Summary card for one booking in My Bookings / My Work Requests lists.
///
/// The server decides what each participant may see; this widget only renders
/// the loaded booking and payment snapshot.
class BookingListCard extends StatelessWidget {
  const BookingListCard({
    super.key,
    required this.item,
    required this.showCustomerName,
    required this.onTap,
  });

  final WorkBookingListItem item;

  /// Customer-facing lists highlight the worker; worker-facing lists
  /// highlight the customer who sent the request.
  final bool showCustomerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final booking = item.booking;
    final payment = item.payment;
    final String title = showCustomerName
        ? booking.customerName
        : booking.workerName;
    final String subtitle = showCustomerName
        ? 'Requested by ${booking.customerName}'
        : booking.workerPrimarySkill;
    final String date = DateFormat('d MMM yyyy').format(booking.workDate);
    final String duration =
        '${booking.numberOfDays} '
        '${booking.numberOfDays == 1 ? 'day' : 'days'}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  BookingStatusBadge(status: booking.status),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              _BookingInfoLine(
                icon: Icons.event_outlined,
                text: '$date · $duration',
              ),
              const SizedBox(height: AppSpacing.xs),
              _BookingInfoLine(
                icon: Icons.location_on_outlined,
                text: booking.workLocation,
              ),
              const SizedBox(height: AppSpacing.md),
              if (payment == null)
                Text(
                  'Payment details unavailable',
                  style: text.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      payment.status == WorkerPaymentStatus.received
                          ? Icons.check_circle_outline
                          : Icons.payments_outlined,
                      size: 16,
                      color: payment.status == WorkerPaymentStatus.received
                          ? colors.primary
                          : colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        '${Money.formatPaise(payment.amountPaise)} · '
                        '${_methodLabel(payment.paymentMethod)} · '
                        '${payment.status.label}',
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Text(
                    'View details',
                    style: text.labelLarge?.copyWith(color: colors.primary),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(Icons.chevron_right, size: 18, color: colors.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _methodLabel(WorkerPaymentMethod method) => switch (method) {
    WorkerPaymentMethod.cash => 'Cash',
    WorkerPaymentMethod.upi => 'UPI',
    WorkerPaymentMethod.unknown => 'Unknown method',
  };
}

class _BookingInfoLine extends StatelessWidget {
  const _BookingInfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 16, color: colors.onSurfaceVariant),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
