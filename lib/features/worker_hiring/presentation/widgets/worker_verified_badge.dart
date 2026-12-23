import 'package:flutter/material.dart';

/// Compact "Verified" pill for approved public worker profiles.
class WorkerVerifiedBadge extends StatelessWidget {
  const WorkerVerifiedBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
          const SizedBox(width: 4),
          Text(
            'Verified',
            style: text.labelSmall?.copyWith(color: colors.onPrimaryContainer),
          ),
        ],
      ),
    );
  }
}
