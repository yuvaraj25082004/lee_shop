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

/// Customer-side booking list: every hire request the signed-in user sent.
///
/// Rows come from `public.work_bookings` filtered by `customer_id` through
/// row-level security. Payment summaries come from the matching
/// `public.work_payments` rows. Tapping a card opens the booking detail screen
/// with lifecycle actions and payment confirmation.
class MyBookingsScreen extends ConsumerStatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  ConsumerState<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends ConsumerState<MyBookingsScreen> {
  WorkerBookingStatus? _filter;

  Future<void> _refresh() async {
    ref.invalidate(myBookingsProvider);
    try {
      await ref.read(myBookingsProvider.future);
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
        appBar: _MyBookingsAppBar(),
        body: EmptyState(
          icon: Icons.cloud_off_outlined,
          title: 'Work Hire unavailable',
          message: 'Supabase is not configured for this build.',
        ),
      );
    }
    if (repo.currentUserId == null) {
      return Scaffold(
        appBar: const _MyBookingsAppBar(),
        body: EmptyState(
          icon: Icons.login_outlined,
          title: 'Sign in to continue',
          message: 'Sign in to see the bookings you requested.',
          action: AppButton(
            label: 'Sign in',
            icon: Icons.login,
            expand: false,
            onPressed: () => context.go(AppRoutes.login),
          ),
        ),
      );
    }

    final AsyncValue<List<WorkBookingListItem>> bookingsState = ref.watch(
      myBookingsProvider,
    );
    return Scaffold(
      appBar: _MyBookingsAppBar(onRefresh: _refresh),
      body: bookingsState.when(
        loading: () => const LoadingView(message: 'Loading your bookings...'),
        error: (Object error, StackTrace stackTrace) => ErrorView(
          key: const Key('my_bookings_error'),
          title: 'Could not load bookings',
          message: mapError(error, stackTrace: stackTrace).userMessage,
          onRetry: _refresh,
        ),
        data: (List<WorkBookingListItem> items) {
          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                key: const Key('my_bookings_empty_list'),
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
                    key: const Key('my_bookings_empty'),
                    icon: Icons.event_note_outlined,
                    title: 'No bookings yet',
                    message:
                        'When you hire a worker, your requests and their '
                        'status will appear here.',
                    action: AppButton(
                      key: const Key('my_bookings_find_workers'),
                      label: 'Find Workers',
                      icon: Icons.search,
                      expand: false,
                      onPressed: () =>
                          context.push(AppRoutes.workHireFindWorkers),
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
              key: const Key('my_bookings_list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              children: <Widget>[
                _StatusFilterBar(
                  keyPrefix: 'my_bookings_filter',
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
                      key: const Key('my_bookings_filtered_empty'),
                      icon: Icons.filter_alt_off_outlined,
                      title: 'No ${_filter?.label.toLowerCase()} bookings',
                      message:
                          'Try another status filter to see your bookings.',
                      action: AppButton(
                        key: const Key('my_bookings_clear_filter'),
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
                      key: Key('my_booking_card_${item.booking.id}'),
                      item: item,
                      showCustomerName: false,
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

class _MyBookingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _MyBookingsAppBar({this.onRefresh});

  final Future<void> Function()? onRefresh;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: const Text('My Bookings'),
      actions: <Widget>[
        IconButton(
          key: const Key('my_bookings_refresh_button'),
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
