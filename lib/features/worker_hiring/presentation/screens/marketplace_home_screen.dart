import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';

/// Landing screen for Work Hire: one account can hire workers or offer work.
class WorkHireHomeScreen extends StatelessWidget {
  const WorkHireHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Work Hire')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: <Widget>[
          Text(
            'Hire local workers or offer your skills.',
            style: text.titleMedium,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Find workers, book them for a job, or register yourself as a '
            'worker.',
            style: text.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'For customers',
            style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          _WorkHireEntryCard(
            key: const Key('work_hire_find_workers_card'),
            icon: Icons.search,
            title: 'Find Workers',
            subtitle:
                'Search available workers by skill, location and daily salary.',
            onTap: () => context.push(AppRoutes.workHireFindWorkers),
          ),
          const SizedBox(height: AppSpacing.md),
          _WorkHireEntryCard(
            key: const Key('work_hire_my_bookings_card'),
            icon: Icons.event_note_outlined,
            title: 'My Bookings',
            subtitle: 'Track the jobs you requested as a customer.',
            onTap: () => context.push(AppRoutes.workHireMyBookings),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'For workers',
            style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.sm),
          _WorkHireEntryCard(
            key: const Key('work_hire_register_card'),
            icon: Icons.badge_outlined,
            title: 'Register as Worker',
            subtitle: 'Create or update your worker profile and availability.',
            onTap: () => context.push(AppRoutes.workHireRegister),
          ),
          const SizedBox(height: AppSpacing.md),
          _WorkHireEntryCard(
            key: const Key('work_hire_my_requests_card'),
            icon: Icons.assignment_ind_outlined,
            title: 'My Work Requests',
            subtitle: 'Review customer requests for your services.',
            onTap: () => context.push(AppRoutes.workHireMyWorkRequests),
          ),
        ],
      ),
    );
  }
}

class _WorkHireEntryCard extends StatelessWidget {
  const _WorkHireEntryCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: <Widget>[
              CircleAvatar(
                radius: 24,
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Icon(icon),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(title, style: text.titleMedium),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      style: text.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
