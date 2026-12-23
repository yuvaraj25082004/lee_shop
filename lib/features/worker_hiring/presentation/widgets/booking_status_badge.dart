import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/worker_booking_status.dart';

/// Colored status pill for a booking lifecycle status.
class BookingStatusBadge extends StatelessWidget {
  const BookingStatusBadge({super.key, required this.status});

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
