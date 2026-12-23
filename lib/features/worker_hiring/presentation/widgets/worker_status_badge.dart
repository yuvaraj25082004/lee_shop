import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../domain/worker_verification_status.dart';

/// Status pill with an icon and text (never colour alone).
class WorkerStatusBadge extends StatelessWidget {
  const WorkerStatusBadge({super.key, required this.status});

  final WorkerVerificationStatus status;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final (
      IconData icon,
      Color foreground,
      Color background,
    ) = switch (status) {
      WorkerVerificationStatus.approved => (
        Icons.verified_outlined,
        colors.onPrimaryContainer,
        colors.primaryContainer,
      ),
      WorkerVerificationStatus.rejected || WorkerVerificationStatus.suspended =>
        (Icons.error_outline, colors.onErrorContainer, colors.errorContainer),
      WorkerVerificationStatus.pending => (
        Icons.hourglass_top_outlined,
        colors.onSecondaryContainer,
        colors.secondaryContainer,
      ),
      WorkerVerificationStatus.unknown => (
        Icons.help_outline,
        colors.onSurfaceVariant,
        colors.surfaceContainerHighest,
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
          Icon(icon, size: 16, color: foreground),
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
