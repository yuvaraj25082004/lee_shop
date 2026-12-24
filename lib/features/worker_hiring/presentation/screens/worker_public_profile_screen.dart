import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/format/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/price_text.dart';
import '../../data/models/public_worker_profile_model.dart';
import '../../data/models/worker_profile_model.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/worker_profile_photo.dart';
import '../widgets/worker_verified_badge.dart';

/// Safe public worker profile loaded from `public.worker_public_profiles`.
///
/// Never receives or displays the worker's mobile number, review metadata or
/// customer data. The Hire button opens the booking form for public workers.
class WorkerPublicProfileScreen extends ConsumerWidget {
  const WorkerPublicProfileScreen({super.key, required this.workerId});

  final String workerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return const Scaffold(
        appBar: _ProfileAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _ProfileAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to view this worker profile.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final AsyncValue<PublicWorkerProfileModel?> profileState = ref.watch(
      publicWorkerProfileProvider(workerId),
    );
    final AsyncValue<WorkerProfileModel?> myProfile = ref.watch(
      myWorkerProfileProvider,
    );

    Future<void> refresh() async {
      ref.invalidate(publicWorkerProfileProvider(workerId));
      try {
        await ref.read(publicWorkerProfileProvider(workerId).future);
      } catch (_) {
        // The error state is rendered from the provider's AsyncValue.
      }
    }

    return Scaffold(
      appBar: _ProfileAppBar(
        onRefresh: () => ref.invalidate(publicWorkerProfileProvider(workerId)),
      ),
      body: profileState.when(
        loading: () => const LoadingView(message: 'Loading worker profile...'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          key: const Key('worker_profile_error'),
          title: 'Could not load profile',
          message: mapError(error, stackTrace: stackTrace).userMessage,
          onRetry: () => ref.invalidate(publicWorkerProfileProvider(workerId)),
        ),
        data: (PublicWorkerProfileModel? worker) {
          if (worker == null) {
            return EmptyState(
              key: const Key('worker_profile_unavailable'),
              icon: Icons.person_off_outlined,
              title: 'Worker unavailable',
              message:
                  'This worker is not listed right now. They may be '
                  'unavailable or awaiting verification.',
              action: AppButton(
                label: 'Back to Find Workers',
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
          return _ProfileBody(
            worker: worker,
            photoUrl: _photoUrlFor(repo, worker),
            isOwnProfile: myProfile.value?.id == worker.id,
            onRefresh: refresh,
          );
        },
      ),
    );
  }

  static String? _photoUrlFor(
    WorkerHiringRepository repo,
    PublicWorkerProfileModel worker,
  ) {
    final String? path = worker.profilePhotoPath;
    if (path == null || path.trim().isEmpty) return null;
    return repo.getPublicPhotoUrl(path);
  }
}

class _ProfileAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ProfileAppBar({this.onRefresh});

  final VoidCallback? onRefresh;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Worker Profile'),
      actions: <Widget>[
        if (onRefresh != null)
          IconButton(
            key: const Key('worker_profile_refresh_button'),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: onRefresh,
          ),
      ],
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.worker,
    required this.photoUrl,
    required this.isOwnProfile,
    required this.onRefresh,
  });

  final PublicWorkerProfileModel worker;
  final String? photoUrl;
  final bool isOwnProfile;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int? years = worker.yearsExperience;
    final String experience = years == null
        ? 'Not specified'
        : '$years ${years == 1 ? 'year' : 'years'}';
    final String additional = worker.additionalSkills.isEmpty
        ? 'None listed'
        : worker.additionalSkills.join(', ');
    final bool canHire = worker.isPubliclyAvailable && !isOwnProfile;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        key: const Key('worker_profile_body'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: <Widget>[
                  WorkerProfilePhoto(photoUrl: photoUrl, size: 112),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    worker.fullName,
                    textAlign: TextAlign.center,
                    style: text.titleLarge,
                  ),
                  if (worker.isVerified) ...<Widget>[
                    const SizedBox(height: AppSpacing.sm),
                    const WorkerVerifiedBadge(),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    worker.primarySkill,
                    textAlign: TextAlign.center,
                    style: text.titleMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      PriceText(
                        worker.expectedDailySalaryPaise,
                        style: text.titleLarge?.copyWith(color: colors.primary),
                      ),
                      Text(
                        ' / day',
                        style: text.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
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
                  Text('Details', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  _DetailRow(
                    label: 'Primary skill',
                    value: worker.primarySkill,
                  ),
                  _DetailRow(label: 'Additional skills', value: additional),
                  _DetailRow(
                    label: 'Daily salary',
                    value:
                        '${Money.formatPaise(worker.expectedDailySalaryPaise)} / day',
                  ),
                  _DetailRow(
                    label: 'Work location',
                    value: worker.workLocation,
                  ),
                  _DetailRow(label: 'Experience', value: experience),
                  _DetailRow(
                    label: 'Availability',
                    value: worker.isAvailable
                        ? 'Available for work'
                        : 'Currently unavailable',
                  ),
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
                  Text('About', style: text.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  Text(worker.description, style: text.bodyMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppButton(
            key: const Key('worker_hire_button'),
            label: isOwnProfile
                ? 'This is your worker profile'
                : canHire
                ? 'Hire this worker'
                : 'Currently unavailable',
            icon: Icons.handshake_outlined,
            onPressed: canHire
                ? () =>
                      context.push(AppRoutes.workHireHireWorkerPath(worker.id))
                : null,
          ),
          if (isOwnProfile) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Manage your details from Register as Worker.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ] else if (!worker.isPubliclyAvailable) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'This worker is not accepting new hire requests right now.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ],
      ),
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
          Expanded(child: Text(value, style: text.bodyMedium)),
        ],
      ),
    );
  }
}
