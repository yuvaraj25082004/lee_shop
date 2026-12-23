import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

/// Compact "Verified" pill for approved public worker profiles.
class WorkerVerifiedBadge extends StatelessWidget {
  const WorkerVerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.verified_outlined,
            size: 14,
            color: colors.onPrimaryContainer,
          ),
          const SizedBox(width: AppSpacing.xs),
          Text(
            'Verified',
            style: text.labelSmall?.copyWith(color: colors.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}
