import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/errors/error_mapper.dart';
import '../../../../core/providers/supabase_provider.dart';
import '../../data/models/public_worker_profile_model.dart';
import '../../data/models/public_worker_search_result.dart';
import '../../data/models/work_booking_list_item.dart';
import '../../data/models/work_booking_model.dart';
import '../../data/models/work_payment_model.dart';
import '../../data/models/worker_profile_model.dart';
import '../../data/repositories/supabase_worker_hiring_repository.dart';
import '../../data/repositories/worker_hiring_repository.dart';
import '../../domain/work_booking_input.dart';
import '../../domain/worker_booking_action.dart';
import '../../domain/worker_profile_input.dart';
import '../../domain/worker_search_query.dart';
import '../../domain/worker_verification_status.dart';

final Provider<WorkerHiringRepository?> workerHiringRepositoryProvider =
    Provider<WorkerHiringRepository?>((ref) {
      final SupabaseClient? client = ref.watch(supabaseClientProvider);
      if (client == null) return null;
      return SupabaseWorkerHiringRepository(client: client);
    });

/// The signed-in user's own worker profile, or null if not registered yet.
final FutureProvider<WorkerProfileModel?> myWorkerProfileProvider =
    FutureProvider<WorkerProfileModel?>((ref) async {
      final WorkerHiringRepository? repo = ref.watch(
        workerHiringRepositoryProvider,
      );
      if (repo == null) return null;
      return repo.getMyWorkerProfile();
    });

/// Admin queue: profiles waiting for verification.
final FutureProvider<List<WorkerProfileModel>> pendingApplicationsProvider =
    FutureProvider<List<WorkerProfileModel>>((ref) async {
      final WorkerHiringRepository? repo = ref.watch(
        workerHiringRepositoryProvider,
      );
      if (repo == null) return const <WorkerProfileModel>[];
      return repo.listProfiles(
        statuses: const <WorkerVerificationStatus>{
          WorkerVerificationStatus.pending,
        },
      );
    });

/// Admin queue: approved (published) workers, for suspension.
final FutureProvider<List<WorkerProfileModel>> approvedWorkersProvider =
    FutureProvider<List<WorkerProfileModel>>((ref) async {
      final WorkerHiringRepository? repo = ref.watch(
        workerHiringRepositoryProvider,
      );
      if (repo == null) return const <WorkerProfileModel>[];
      return repo.listProfiles(
        statuses: const <WorkerVerificationStatus>{
          WorkerVerificationStatus.approved,
        },
      );
    });

/// Orchestrates profile save and availability updates for the signed-in
/// worker.
///
/// Guards against duplicate taps: while a request is in flight further calls
/// return `false` without hitting the network.
class WorkerProfileController
    extends Notifier<AsyncValue<WorkerProfileModel?>> {
  @override
  AsyncValue<WorkerProfileModel?> build() => const AsyncValue.data(null);

  Future<bool> saveProfile(WorkerProfileInput input) {
    return _run((WorkerHiringRepository repo) => repo.saveProfile(input));
  }

  Future<bool> setAvailability({required bool isAvailable}) {
    return _run(
      (WorkerHiringRepository repo) =>
          repo.setAvailability(isAvailable: isAvailable),
    );
  }

  Future<bool> _run(
    Future<WorkerProfileModel> Function(WorkerHiringRepository repo) action,
  ) async {
    if (state.isLoading) return false;
    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      state = AsyncValue<WorkerProfileModel?>.error(
        const UnexpectedException(cause: 'Supabase is not configured.'),
        StackTrace.current,
      );
      return false;
    }
    state = const AsyncValue<WorkerProfileModel?>.loading();
    try {
      final WorkerProfileModel profile = await action(repo);
      state = AsyncValue<WorkerProfileModel?>.data(profile);
      ref.invalidate(myWorkerProfileProvider);
      return true;
    } catch (error, stackTrace) {
      state = AsyncValue<WorkerProfileModel?>.error(
        mapError(error, stackTrace: stackTrace),
        stackTrace,
      );
      return false;
    }
  }
}

final NotifierProvider<WorkerProfileController, AsyncValue<WorkerProfileModel?>>
workerProfileControllerProvider =
    NotifierProvider<WorkerProfileController, AsyncValue<WorkerProfileModel?>>(
      WorkerProfileController.new,
    );

/// Number of public worker profiles fetched per search page.
const int kWorkerSearchPageSize = 10;

/// Loads one safe public worker profile from `worker_public_profiles`.
final publicWorkerProfileProvider =
    FutureProvider.family<PublicWorkerProfileModel?, String>((
      ref,
      workerId,
    ) async {
      final WorkerHiringRepository? repo = ref.watch(
        workerHiringRepositoryProvider,
      );
      if (repo == null) return null;
      return repo.getPublicWorker(workerId);
    });

/// Loads one booking visible to the signed-in participant.
final workBookingProvider = FutureProvider.family<WorkBookingModel?, String>((
  ref,
  bookingId,
) async {
  final WorkerHiringRepository? repo = ref.watch(
    workerHiringRepositoryProvider,
  );
  if (repo == null) return null;
  return repo.getBooking(bookingId);
});

/// Loads the payment record for a booking visible to the signed-in participant.
final workPaymentProvider = FutureProvider.family<WorkPaymentModel?, String>((
  ref,
  bookingId,
) async {
  final WorkerHiringRepository? repo = ref.watch(
    workerHiringRepositoryProvider,
  );
  if (repo == null) return null;
  return repo.getPayment(bookingId);
});

/// My Bookings: customer-side hire requests, newest first.
final myBookingsProvider = FutureProvider<List<WorkBookingListItem>>((
  ref,
) async {
  final WorkerHiringRepository? repo = ref.watch(
    workerHiringRepositoryProvider,
  );
  if (repo == null) return const <WorkBookingListItem>[];
  return repo.listMyBookings();
}, retry: (_, _) => null);

/// My Work Requests: worker-side incoming requests, newest first.
final myWorkRequestsProvider = FutureProvider<List<WorkBookingListItem>>((
  ref,
) async {
  final WorkerHiringRepository? repo = ref.watch(
    workerHiringRepositoryProvider,
  );
  if (repo == null) return const <WorkBookingListItem>[];
  return repo.listMyWorkRequests();
}, retry: (_, _) => null);

/// Orchestrates booking creation and guarded lifecycle actions.
///
/// While a request is in flight further calls return null without hitting
/// the network, guarding against duplicate taps.
class WorkerBookingController extends Notifier<AsyncValue<WorkBookingModel?>> {
  @override
  AsyncValue<WorkBookingModel?> build() => const AsyncValue.data(null);

  Future<WorkBookingModel?> createBooking(WorkBookingInput input) {
    return _run((WorkerHiringRepository repo) => repo.createBooking(input));
  }

  Future<WorkBookingModel?> applyAction({
    required String bookingId,
    required WorkerBookingAction action,
    String? reason,
  }) {
    return _run(
      (WorkerHiringRepository repo) => repo.updateBookingStatus(
        bookingId: bookingId,
        action: action,
        reason: reason,
      ),
      invalidateBookingId: bookingId,
    );
  }

  Future<WorkBookingModel?> _run(
    Future<WorkBookingModel> Function(WorkerHiringRepository repo) action, {
    String? invalidateBookingId,
  }) async {
    if (state.isLoading) return null;
    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      state = AsyncValue<WorkBookingModel?>.error(
        const UnexpectedException(cause: 'Supabase is not configured.'),
        StackTrace.current,
      );
      return null;
    }
    state = const AsyncValue<WorkBookingModel?>.loading();
    try {
      final WorkBookingModel booking = await action(repo);
      state = AsyncValue<WorkBookingModel?>.data(booking);
      _invalidateBookingLists();
      if (invalidateBookingId != null) {
        ref.invalidate(workBookingProvider(invalidateBookingId));
      }
      return booking;
    } catch (error, stackTrace) {
      state = AsyncValue<WorkBookingModel?>.error(
        mapError(error, stackTrace: stackTrace),
        stackTrace,
      );
      return null;
    }
  }

  void _invalidateBookingLists() {
    ref.invalidate(myBookingsProvider);
    ref.invalidate(myWorkRequestsProvider);
  }
}

final NotifierProvider<WorkerBookingController, AsyncValue<WorkBookingModel?>>
workerBookingControllerProvider =
    NotifierProvider<WorkerBookingController, AsyncValue<WorkBookingModel?>>(
      WorkerBookingController.new,
    );

/// Orchestrates marking a pending payment as received for the worker.
///
/// While a request is in flight further calls return null without hitting
/// the network, guarding against duplicate taps.
class WorkerPaymentController extends Notifier<AsyncValue<WorkPaymentModel?>> {
  @override
  AsyncValue<WorkPaymentModel?> build() => const AsyncValue.data(null);

  Future<WorkPaymentModel?> markReceived({
    required String bookingId,
    String? confirmationDetails,
  }) async {
    if (state.isLoading) return null;
    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      state = AsyncValue<WorkPaymentModel?>.error(
        const UnexpectedException(cause: 'Supabase is not configured.'),
        StackTrace.current,
      );
      return null;
    }
    state = const AsyncValue<WorkPaymentModel?>.loading();
    try {
      final WorkPaymentModel payment = await repo.markPaymentReceived(
        bookingId: bookingId,
        confirmationDetails: confirmationDetails,
      );
      state = AsyncValue<WorkPaymentModel?>.data(payment);
      ref.invalidate(workPaymentProvider(bookingId));
      ref.invalidate(myBookingsProvider);
      ref.invalidate(myWorkRequestsProvider);
      return payment;
    } catch (error, stackTrace) {
      state = AsyncValue<WorkPaymentModel?>.error(
        mapError(error, stackTrace: stackTrace),
        stackTrace,
      );
      return null;
    }
  }
}

final NotifierProvider<WorkerPaymentController, AsyncValue<WorkPaymentModel?>>
workerPaymentControllerProvider =
    NotifierProvider<WorkerPaymentController, AsyncValue<WorkPaymentModel?>>(
      WorkerPaymentController.new,
    );

enum WorkerSearchStatus { initial, loading, loaded, error }

/// UI state for Find Workers: applied filters, loaded pages and errors.
class WorkerSearchState {
  const WorkerSearchState({
    this.query = const WorkerSearchQuery(),
    this.workers = const <PublicWorkerProfileModel>[],
    this.page = 0,
    this.hasMore = false,
    this.status = WorkerSearchStatus.initial,
    this.isLoadingMore = false,
    this.errorMessage,
    this.loadMoreError,
  });

  static const Object _unset = Object();

  final WorkerSearchQuery query;
  final List<PublicWorkerProfileModel> workers;

  /// Zero-based index of the last successfully loaded page.
  final int page;
  final bool hasMore;
  final WorkerSearchStatus status;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? loadMoreError;

  bool get isInitialLoading =>
      status == WorkerSearchStatus.initial ||
      status == WorkerSearchStatus.loading;

  WorkerSearchState copyWith({
    WorkerSearchQuery? query,
    List<PublicWorkerProfileModel>? workers,
    int? page,
    bool? hasMore,
    WorkerSearchStatus? status,
    bool? isLoadingMore,
    Object? errorMessage = _unset,
    Object? loadMoreError = _unset,
  }) {
    return WorkerSearchState(
      query: query ?? this.query,
      workers: workers ?? this.workers,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      status: status ?? this.status,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      loadMoreError: identical(loadMoreError, _unset)
          ? this.loadMoreError
          : loadMoreError as String?,
    );
  }
}

/// Paginated public worker search with stale-response protection.
class WorkerSearchController extends Notifier<WorkerSearchState> {
  int _requestToken = 0;

  @override
  WorkerSearchState build() => const WorkerSearchState();

  Future<void> ensureLoaded() async {
    if (state.status != WorkerSearchStatus.initial) return;
    await search(const WorkerSearchQuery());
  }

  Future<void> search(WorkerSearchQuery query) async {
    if (state.status == WorkerSearchStatus.loading && state.query == query) {
      return;
    }
    final int token = ++_requestToken;
    state = WorkerSearchState(query: query, status: WorkerSearchStatus.loading);

    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      if (token != _requestToken) return;
      state = state.copyWith(
        status: WorkerSearchStatus.error,
        errorMessage: 'Supabase is not configured for this build.',
      );
      return;
    }

    try {
      final PublicWorkerSearchResult result = await repo.searchPublicWorkers(
        skill: query.skill,
        locationQuery: query.locationQuery,
        minSalaryPaise: query.minSalaryPaise,
        maxSalaryPaise: query.maxSalaryPaise,
        page: 0,
        pageSize: kWorkerSearchPageSize,
      );
      if (token != _requestToken) return;
      state = state.copyWith(
        workers: result.workers,
        page: 0,
        hasMore: result.hasMore,
        status: WorkerSearchStatus.loaded,
        isLoadingMore: false,
        errorMessage: null,
        loadMoreError: null,
      );
    } catch (error, stackTrace) {
      if (token != _requestToken) return;
      state = state.copyWith(
        status: WorkerSearchStatus.error,
        errorMessage: mapError(error, stackTrace: stackTrace).userMessage,
      );
    }
  }

  Future<void> refresh() async {
    final WorkerSearchQuery query = state.status == WorkerSearchStatus.initial
        ? const WorkerSearchQuery()
        : state.query;
    await search(query);
  }

  Future<void> loadMore() async {
    final WorkerSearchState current = state;
    if (current.status != WorkerSearchStatus.loaded ||
        current.isLoadingMore ||
        !current.hasMore) {
      return;
    }
    final int token = _requestToken;
    final int nextPage = current.page + 1;
    state = current.copyWith(isLoadingMore: true, loadMoreError: null);

    final WorkerHiringRepository? repo = ref.read(
      workerHiringRepositoryProvider,
    );
    if (repo == null) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: 'Supabase is not configured for this build.',
      );
      return;
    }

    try {
      final PublicWorkerSearchResult result = await repo.searchPublicWorkers(
        skill: current.query.skill,
        locationQuery: current.query.locationQuery,
        minSalaryPaise: current.query.minSalaryPaise,
        maxSalaryPaise: current.query.maxSalaryPaise,
        page: nextPage,
        pageSize: kWorkerSearchPageSize,
      );
      if (token != _requestToken) return;
      final Set<String> existingIds = state.workers
          .map((PublicWorkerProfileModel worker) => worker.id)
          .toSet();
      final List<PublicWorkerProfileModel> appended = result.workers
          .where(
            (PublicWorkerProfileModel worker) =>
                !existingIds.contains(worker.id),
          )
          .toList(growable: false);
      state = state.copyWith(
        workers: <PublicWorkerProfileModel>[...state.workers, ...appended],
        page: nextPage,
        hasMore: result.hasMore,
        isLoadingMore: false,
        loadMoreError: null,
      );
    } catch (error, stackTrace) {
      if (token != _requestToken) return;
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: mapError(error, stackTrace: stackTrace).userMessage,
      );
    }
  }
}

final NotifierProvider<WorkerSearchController, WorkerSearchState>
workerSearchControllerProvider =
    NotifierProvider<WorkerSearchController, WorkerSearchState>(
      WorkerSearchController.new,
    );
