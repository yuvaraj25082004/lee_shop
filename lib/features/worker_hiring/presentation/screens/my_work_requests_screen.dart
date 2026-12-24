import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_routes.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../data/models/work_booking_list_item.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/worker_booking_status.dart';
import '../providers/worker_hiring_providers.dart';
import '../widgets/booking_list_card.dart';

/// Worker-side incoming request list: every customer hire request assigned to
/// the signed-in worker.
///
/// Rows come from `public.work_bookings` filtered by `worker_user_id` through
/// row-level security. Tapping a card opens Booking Details where the worker
/// can accept or reject pending requests, start accepted work, mark work
/// completed and confirm payment received.
class MyWorkRequestsScreen extends ConsumerStatefulWidget {
  const MyWorkRequestsScreen({super.key});

  @override
  ConsumerState<MyWorkRequestsScreen> createState() =>
      _MyWorkRequestsScreenState();
}

class _MyWorkRequestsScreenState extends ConsumerState<MyWorkRequestsScreen> {
  WorkerBookingStatus? _filter;

  Future<void> _refresh() async {
    ref.invalidate(myWorkRequestsProvider);
    try {
      await ref.read(myWorkRequestsProvider.future);
    } catch (_) {
      // The error state is rendered from the provider's AsyncValue.
    }
  }

  List<WorkBookingListItem> _applyFilter(List<WorkBookingListItem> items) {
    final WorkerBookingStatus? filter = _filter;
    if (filter == null) return items;
    return items
        .where((WorkBookingListItem item) => item.booking.status == filter)
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final WorkerHiringRepository? repo = ref.watch(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      return const Scaffold(
        appBar: _MyRequestsAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _MyRequestsAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to review customer requests for your services.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final AsyncValue<List<WorkBookingListItem>> requestsState = ref.watch(
      myWorkRequestsProvider,
    );
    return Scaffold(
      appBar: _MyRequestsAppBar(onRefresh: _refresh),
      body: requestsState.when(
        loading: () =>
            const LoadingView(message: 'Loading customer requests...'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          key: const Key('my_work_requests_error'),
          title: 'Could not load work requests',
          message: mapError(error, stackTrace: stackTrace).userMessage,
          onRetry: _refresh,
        ),
        data: (List<WorkBookingListItem> items) {
          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                key: const Key('my_work_requests_empty_list'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                children: <Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  EmptyState(
                    key: const Key('my_work_requests_empty'),
                    icon: Icons.assignment_ind_outlined,
                    title: 'No work requests yet',
                    message:
                        'When a customer hires you, their request will appear '
                        'here for you to accept or reject.',
                    action: AppButton(
                      key: const Key('my_work_requests_register'),
                      label: 'Register as Worker',
                      icon: Icons.badge_outlined,
                      expand: false,
                      onPressed: () => context.push(AppRoutes.workHireRegister),
                    ),
                  ),
                ],
              ),
            );
          }

          final List<WorkBookingListItem> filtered = _applyFilter(items);
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              key: const Key('my_work_requests_list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: <Widget>[
                Text(
                  'Accept or reject new requests, then update progress and '
                  'payment from each request.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _StatusFilterBar(
                  keyPrefix: 'my_work_requests_filter',
                  selected: _filter,
                  onSelected: (WorkerBookingStatus? status) {
                    setState(() => _filter = status);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xxl,
                    ),
                    child: EmptyState(
                      key: const Key('my_work_requests_filtered_empty'),
                      icon: Icons.filter_alt_off_outlined,
                      title: 'No ${_filter?.label.toLowerCase()} requests',
                      message: 'Try another status filter to see requests.',
                      action: AppButton(
                        key: const Key('my_work_requests_clear_filter'),
                        label: 'Show all',
                        icon: Icons.filter_alt_off_outlined,
                        variant: AppButtonVariant.outlined,
                        expand: false,
                        onPressed: () => setState(() => _filter = null),
                      ),
                    ),
                  )
                else
                  for (final WorkBookingListItem item in filtered) ...<Widget>[
                    BookingListCard(
                      key: Key('my_work_request_card_${item.booking.id}'),
                      item: item,
                      showCustomerName: true,
                      onTap: () => context.push(
                        AppRoutes.workHireBookingDetailPath(item.booking.id),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MyRequestsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _MyRequestsAppBar({this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('My Work Requests'),
      actions: <Widget>[
        IconButton(
          key: const Key('my_work_requests_refresh_button'),
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
          onPressed: onRefresh == null ? null : () => onRefresh!(),
        ),
      ],
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.keyPrefix,
    required this.selected,
    required this.onSelected,
  });

  final String keyPrefix;
  final WorkerBookingStatus? selected;
  final ValueChanged<WorkerBookingStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: ChoiceChip(
              key: Key('${keyPrefix}_all'),
              label: const Text('All'),
              selected: selected == null,
              onSelected: (_) => onSelected(null),
            ),
          ),
          for (final WorkerBookingStatus status in WorkerBookingStatus.values)
            if (status != WorkerBookingStatus.unknown)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  key: Key('${keyPrefix}_${status.dbValue.toLowerCase()}'),
                  label: Text(status.label),
                  selected: selected == status,
                  onSelected: (_) => onSelected(status),
                ),
              ),
        ],
      ),
    );
  }
}
