import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/format/money.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/price_text.dart';
import '../../data/models/public_worker_profile_model.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/worker_search_query.dart';
import '../../domain/worker_skills.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/worker_profile_photo.dart';
import '../widgets/worker_verified_badge.dart';

/// Public Find Workers search, filters and paginated results.
///
/// Reads only `public.worker_public_profiles`, which is limited to approved,
/// available workers and never exposes mobile numbers or private review data.
class FindWorkersScreen extends ConsumerStatefulWidget {
  const FindWorkersScreen({super.key});

  @override
  ConsumerState<FindWorkersScreen> createState() => _FindWorkersScreenState();
}

class _FindWorkersScreenState extends ConsumerState<FindWorkersScreen> {
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _minSalaryController = TextEditingController();
  final TextEditingController _maxSalaryController = TextEditingController();
  final GlobalKey<FormFieldState<String>> _skillFieldKey =
      GlobalKey<FormFieldState<String>>();

  String _skill = '';
  String? _filterError;

  @override
  void initState() {
    super.initState();
    final WorkerSearchState existing = ref.read(workerSearchControllerProvider);
    final WorkerSearchQuery query = existing.query;
    _skill = query.skill ?? '';
    _locationController.text = query.locationQuery ?? '';
    _minSalaryController.text = _paiseToInput(query.minSalaryPaise);
    _maxSalaryController.text = _paiseToInput(query.maxSalaryPaise);
    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo != null && repo.currentUserId != null) {
      Future<void>.microtask(() {
        if (!mounted) return;
        ref.read(workerSearchControllerProvider.notifier).ensureLoaded();
      });
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _minSalaryController.dispose();
    _maxSalaryController.dispose();
    super.dispose();
  }

  static String _paiseToInput(int? paise) {
    if (paise == null) return '';
    final int whole = paise ~/ 100;
    final int fraction = paise % 100;
    if (fraction == 0) return '$whole';
    return '$whole.${fraction.toString().padLeft(2, '0')}';
  }

  void _onFilterEdited(String _) {
    if (_filterError != null) {
      setState(() => _filterError = null);
    }
  }

  void _onSearch() {
    final String location = _locationController.text.trim();
    final String minText = _minSalaryController.text.trim();
    final String maxText = _maxSalaryController.text.trim();
    int? minPaise;
    int? maxPaise;
    String? error;

    if (location.length > 120) {
      error = 'Location must be 120 characters or fewer.';
    }
    if (error == null && minText.isNotEmpty) {
      minPaise = Money.parseRupeesToPaise(minText);
      if (minPaise == null || minPaise > 10000000) {
        error = 'Enter a valid minimum daily salary up to ₹1,00,000.';
      }
    }
    if (error == null && maxText.isNotEmpty) {
      maxPaise = Money.parseRupeesToPaise(maxText);
      if (maxPaise == null || maxPaise > 10000000) {
        error = 'Enter a valid maximum daily salary up to ₹1,00,000.';
      }
    }
    if (error == null &&
        minPaise != null &&
        maxPaise != null &&
        minPaise > maxPaise) {
      error = 'Minimum salary cannot be more than maximum salary.';
    }
    if (error != null) {
      setState(() => _filterError = error);
      return;
    }

    setState(() => _filterError = null);
    FocusScope.of(context).unfocus();
    ref
        .read(workerSearchControllerProvider.notifier)
        .search(
          WorkerSearchQuery(
            skill: _skill.isEmpty ? null : _skill,
            locationQuery: location.isEmpty ? null : location,
            minSalaryPaise: minPaise,
            maxSalaryPaise: maxPaise,
          ),
        );
  }

  void _clearFilters() {
    setState(() {
      _skill = '';
      _locationController.clear();
      _minSalaryController.clear();
      _maxSalaryController.clear();
      _filterError = null;
    });
    _skillFieldKey.currentState?.didChange('');
    FocusScope.of(context).unfocus();
    ref
        .read(workerSearchControllerProvider.notifier)
        .search(const WorkerSearchQuery());
  }

  Future<void> _refresh() async {
    await ref.read(workerSearchControllerProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return const Scaffold(
        appBar: _FindWorkersAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _FindWorkersAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to browse available workers.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final WorkerSearchState state = ref.watch(workerSearchControllerProvider);
    final bool isSearching = state.status == WorkerSearchStatus.loading;
    return Scaffold(
      appBar: _FindWorkersAppBar(onRefresh: isSearching ? null : _refresh),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const Key('find_workers_list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          children: <Widget>[
            _FilterCard(
              skillFieldKey: _skillFieldKey,
              skill: _skill,
              locationController: _locationController,
              minSalaryController: _minSalaryController,
              maxSalaryController: _maxSalaryController,
              errorText: _filterError,
              isSearching: isSearching,
              onSkillChanged: (String value) {
                setState(() {
                  _skill = value;
                  _filterError = null;
                });
              },
              onFilterEdited: _onFilterEdited,
              onSearch: _onSearch,
              onClear: _clearFilters,
            ),
            const SizedBox(height: AppSpacing.lg),
            ..._buildResults(context, repo, state),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildResults(
    BuildContext context,
    WorkerHiringRepository repo,
    WorkerSearchState state,
  ) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    if (state.isInitialLoading) {
      return const <Widget>[
        SizedBox(
          height: 180,
          child: LoadingView(message: 'Finding available workers...'),
        ),
      ];
    }

    if (state.status == WorkerSearchStatus.error) {
      return <Widget>[
        ErrorView(
          key: const Key('find_workers_error'),
          title: 'Could not load workers',
          message:
              state.errorMessage ?? 'Something went wrong. Please try again.',
          onRetry: () {
            ref
                .read(workerSearchControllerProvider.notifier)
                .search(state.query);
          },
        ),
      ];
    }

    if (state.workers.isEmpty) {
      final bool hasFilters = state.query.hasFilters;
      return <Widget>[
        EmptyState(
          key: const Key('find_workers_empty'),
          icon: Icons.search_off_outlined,
          title: 'No workers found',
          message: hasFilters
              ? 'Try changing your filters or clear them to see all '
                    'available workers.'
              : 'Approved and available workers will appear here.',
          action: hasFilters
              ? AppButton(
                  key: const Key('find_workers_empty_clear'),
                  label: 'Clear filters',
                  icon: Icons.filter_alt_off_outlined,
                  variant: AppButtonVariant.outlined,
                  expand: false,
                  onPressed: _clearFilters,
                )
              : null,
        ),
      ];
    }

    return <Widget>[
      Text(
        'Showing ${state.workers.length} available '
        'worker${state.workers.length == 1 ? '' : 's'}',
        key: const Key('find_workers_count'),
        style: text.titleSmall?.copyWith(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: AppSpacing.sm),
      for (final PublicWorkerProfileModel worker in state.workers) ...<Widget>[
        _WorkerCard(
          key: Key('worker_card_${worker.id}'),
          worker: worker,
          photoUrl: _photoUrlFor(repo, worker),
          onTap: () =>
              context.push(AppRoutes.workHireWorkerProfilePath(worker.id)),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (state.loadMoreError != null) ...<Widget>[
        Text(
          state.loadMoreError!,
          key: const Key('find_workers_load_more_error'),
          style: text.bodyMedium?.copyWith(color: colors.error),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
      if (state.hasMore)
        AppButton(
          key: const Key('find_workers_load_more'),
          label: state.loadMoreError == null
              ? 'Load more workers'
              : 'Try loading more again',
          icon: Icons.expand_more,
          variant: AppButtonVariant.outlined,
          isLoading: state.isLoadingMore,
          onPressed: state.isLoadingMore
              ? null
              : () {
                  ref.read(workerSearchControllerProvider.notifier).loadMore();
                },
        ),
    ];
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

class _FindWorkersAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _FindWorkersAppBar({this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('Find Workers'),
      actions: <Widget>[
        IconButton(
          key: const Key('find_workers_refresh_button'),
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: onRefresh == null ? null : () => onRefresh!(),
        ),
      ],
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.skillFieldKey,
    required this.skill,
    required this.locationController,
    required this.minSalaryController,
    required this.maxSalaryController,
    required this.errorText,
    required this.isSearching,
    required this.onSkillChanged,
    required this.onFilterEdited,
    required this.onSearch,
    required this.onClear,
  });

  final GlobalKey<FormFieldState<String>> skillFieldKey;
  final String skill;
  final TextEditingController locationController;
  final TextEditingController minSalaryController;
  final TextEditingController maxSalaryController;
  final String? errorText;
  final bool isSearching;
  final ValueChanged<String> onSkillChanged;
  final ValueChanged<String> onFilterEdited;
  final VoidCallback onSearch;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Card(
      key: const Key('worker_filter_card'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Filter workers', style: text.titleMedium),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Only approved and available workers are shown.',
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.lg),
            KeyedSubtree(
              key: const Key('worker_filter_skill'),
              child: DropdownButtonFormField<String>(
                key: skillFieldKey,
                initialValue: skill,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Skill',
                  prefixIcon: Icon(Icons.handyman_outlined),
                ),
                items: <DropdownMenuItem<String>>[
                  const DropdownMenuItem<String>(
                    value: '',
                    child: Text('All skills'),
                  ),
                  ...kWorkerPrimarySkills.map(
                    (String item) => DropdownMenuItem<String>(
                      value: item,
                      child: Text(item),
                    ),
                  ),
                ],
                onChanged: isSearching
                    ? null
                    : (String? value) => onSkillChanged(value ?? ''),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AppTextField(
              key: const Key('worker_filter_location'),
              controller: locationController,
              label: 'Location',
              hint: 'Town, city or area',
              prefixIcon: Icons.location_on_outlined,
              textInputAction: TextInputAction.next,
              onChanged: onFilterEdited,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Daily salary range (₹)',
              style: text.labelLarge?.copyWith(color: colors.onSurface),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: const Key('worker_filter_min_salary'),
                    controller: minSalaryController,
                    label: 'Minimum',
                    hint: 'e.g. 500',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    onChanged: onFilterEdited,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: AppTextField(
                    key: const Key('worker_filter_max_salary'),
                    controller: maxSalaryController,
                    label: 'Maximum',
                    hint: 'e.g. 1500',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.done,
                    onChanged: onFilterEdited,
                    onFieldSubmitted: (_) {
                      if (!isSearching) onSearch();
                    },
                  ),
                ),
              ],
            ),
            if (errorText != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              Text(
                errorText!,
                key: const Key('worker_filter_error'),
                style: text.bodyMedium?.copyWith(color: colors.error),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: <Widget>[
                AppButton(
                  key: const Key('worker_filter_search'),
                  label: 'Search',
                  icon: Icons.search,
                  expand: false,
                  isLoading: isSearching,
                  onPressed: isSearching ? null : onSearch,
                ),
                AppButton(
                  key: const Key('worker_filter_clear'),
                  label: 'Clear',
                  icon: Icons.filter_alt_off_outlined,
                  variant: AppButtonVariant.outlined,
                  expand: false,
                  onPressed: isSearching ? null : onClear,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerCard extends StatelessWidget {
  const _WorkerCard({
    super.key,
    required this.worker,
    required this.photoUrl,
    required this.onTap,
  });

  final PublicWorkerProfileModel worker;
  final String? photoUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int? years = worker.yearsExperience;
    final String experience = years == null
        ? 'Experience not specified'
        : '$years ${years == 1 ? 'year' : 'years'} experience';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              WorkerProfilePhoto(photoUrl: photoUrl, size: 76),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            worker.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.titleMedium,
                          ),
                        ),
                        if (worker.isVerified) ...<Widget>[
                          const SizedBox(width: AppSpacing.sm),
                          const WorkerVerifiedBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      worker.primarySkill,
                      style: text.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (worker.additionalSkills.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Also: ${worker.additionalSkills.join(', ')}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    _InfoLine(
                      icon: Icons.location_on_outlined,
                      text: worker.workLocation,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _InfoLine(
                      icon: Icons.work_history_outlined,
                      text: experience,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        PriceText(
                          worker.expectedDailySalaryPaise,
                          style: text.titleMedium?.copyWith(
                            color: colors.primary,
                          ),
                        ),
                        Text(
                          '/ day',
                          style: text.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.check_circle_outline,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Available',
                            style: text.labelMedium?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
