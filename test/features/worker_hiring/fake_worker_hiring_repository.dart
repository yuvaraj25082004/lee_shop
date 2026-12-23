// ignore_for_file: prefer_initializing_formals

import 'dart:typed_data';

import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_search_result.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_list_item.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_payment_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/data/repositories/worker_hiring_repository.dart';
import 'package:lee_shop/features/worker_hiring/domain/work_booking_input.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_action.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_profile_input.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_verification_status.dart';

WorkerProfileModel fakeWorker({
  String id = 'w1',
  String userId = 'u1',
  String fullName = 'Ravi Kumar',
  String mobileNumber = '9876543210',
  String primarySkill = 'Electrician',
  List<String> additionalSkills = const <String>['Plumber'],
  String description = 'Synthetic test description for wiring work.',
  int expectedDailySalaryPaise = 80000,
  String workLocation = 'Chennai',
  String? profilePhotoPath,
  int? yearsExperience = 5,
  bool isAvailable = true,
  WorkerVerificationStatus status = WorkerVerificationStatus.pending,
  String? statusReason,
}) {
  final DateTime now = DateTime.utc(2026, 1, 1);
  return WorkerProfileModel(
    id: id,
    userId: userId,
    fullName: fullName,
    mobileNumber: mobileNumber,
    primarySkill: primarySkill,
    additionalSkills: additionalSkills,
    description: description,
    expectedDailySalaryPaise: expectedDailySalaryPaise,
    workLocation: workLocation,
    profilePhotoPath: profilePhotoPath,
    yearsExperience: yearsExperience,
    isAvailable: isAvailable,
    status: status,
    statusReason: statusReason,
    createdAt: now,
    updatedAt: now,
  );
}

PublicWorkerProfileModel fakePublicWorker({
  String id = 'w1',
  String fullName = 'Ravi Kumar',
  String primarySkill = 'Electrician',
  List<String> additionalSkills = const <String>['Plumber'],
  String description = 'Synthetic test description for wiring work.',
  int expectedDailySalaryPaise = 80000,
  String workLocation = 'Chennai',
  String? profilePhotoPath,
  int? yearsExperience = 5,
  bool isAvailable = true,
  WorkerVerificationStatus status = WorkerVerificationStatus.approved,
}) {
  final DateTime now = DateTime.utc(2026, 1, 1);
  return PublicWorkerProfileModel(
    id: id,
    fullName: fullName,
    primarySkill: primarySkill,
    additionalSkills: additionalSkills,
    description: description,
    expectedDailySalaryPaise: expectedDailySalaryPaise,
    workLocation: workLocation,
    profilePhotoPath: profilePhotoPath,
    yearsExperience: yearsExperience,
    isAvailable: isAvailable,
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

WorkBookingModel fakeBooking({
  String id = 'b1',
  String customerId = 'u1',
  String customerName = 'Test Customer',
  String workerProfileId = 'w1',
  String workerUserId = 'worker_user_w1',
  String workerName = 'Ravi Kumar',
  String workerPrimarySkill = 'Electrician',
  String workDescription = 'Fix wiring in the kitchen and hall.',
  String workLocation = 'Chennai',
  DateTime? workDate,
  int numberOfDays = 2,
  String contactNumber = '9876543210',
  String? additionalInstructions,
  WorkerPaymentMethod paymentMethod = WorkerPaymentMethod.cash,
  int dailySalaryPaise = 80000,
  int? estimatedTotalPaise,
  WorkerBookingStatus status = WorkerBookingStatus.pending,
  String? statusReason,
}) {
  final DateTime now = DateTime.utc(2026, 1, 1);
  return WorkBookingModel(
    id: id,
    customerId: customerId,
    customerName: customerName,
    workerProfileId: workerProfileId,
    workerUserId: workerUserId,
    workerName: workerName,
    workerPrimarySkill: workerPrimarySkill,
    workDescription: workDescription,
    workLocation: workLocation,
    workDate: workDate ?? DateTime(2026, 12, 25),
    numberOfDays: numberOfDays,
    contactNumber: contactNumber,
    additionalInstructions: additionalInstructions,
    paymentMethod: paymentMethod,
    dailySalaryPaise: dailySalaryPaise,
    estimatedTotalPaise: estimatedTotalPaise ?? dailySalaryPaise * numberOfDays,
    status: status,
    statusReason: statusReason,
    createdAt: now,
    updatedAt: now,
  );
}

WorkPaymentModel fakePayment({
  String id = 'p1',
  String bookingId = 'b1',
  String customerId = 'u1',
  String workerUserId = 'worker_user_w1',
  int amountPaise = 160000,
  WorkerPaymentMethod paymentMethod = WorkerPaymentMethod.cash,
  WorkerPaymentStatus status = WorkerPaymentStatus.pending,
  DateTime? receivedAt,
  String? receivedBy,
  String? confirmationDetails,
}) {
  final DateTime now = DateTime.utc(2026, 1, 1);
  return WorkPaymentModel(
    id: id,
    bookingId: bookingId,
    customerId: customerId,
    workerUserId: workerUserId,
    amountPaise: amountPaise,
    paymentMethod: paymentMethod,
    status: status,
    receivedAt: receivedAt,
    receivedBy: receivedBy,
    confirmationDetails: confirmationDetails,
    createdAt: now,
    updatedAt: now,
  );
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// In-memory fake used by widget tests. No network, no Supabase.
class FakeWorkerHiringRepository implements WorkerHiringRepository {
  FakeWorkerHiringRepository({
    WorkerProfileModel? profile,
    this.currentUserId = 'u1',
    this.profileError,
    this.listError,
    this.saveError,
    this.availabilityError,
    this.moderationError,
    this.publicSearchError,
    this.publicProfileError,
    this.createBookingError,
    this.bookingError,
    this.bookingStatusError,
    this.myBookingsError,
    this.myWorkRequestsError,
    this.paymentError,
    this.paymentUpdateError,
    this.autoCreatePayments = true,
    this.delay = Duration.zero,
    List<WorkerProfileModel>? pending,
    List<WorkerProfileModel>? approved,
    List<PublicWorkerProfileModel>? publicWorkers,
    List<WorkBookingModel>? bookings,
    List<WorkPaymentModel>? payments,
  }) : _profile = profile,
       pendingWorkers = pending ?? <WorkerProfileModel>[],
       approvedWorkers = approved ?? <WorkerProfileModel>[],
       publicWorkers = publicWorkers ?? const <PublicWorkerProfileModel>[],
       bookings = bookings ?? <WorkBookingModel>[],
       payments = payments ?? <WorkPaymentModel>[];

  @override
  final String? currentUserId;

  WorkerProfileModel? _profile;
  Object? profileError;
  Object? listError;
  Object? saveError;
  Object? availabilityError;
  Object? moderationError;
  Object? publicSearchError;
  Object? publicProfileError;
  Object? createBookingError;
  Object? bookingError;
  Object? bookingStatusError;
  Object? myBookingsError;
  Object? myWorkRequestsError;
  Object? paymentError;
  Object? paymentUpdateError;
  final bool autoCreatePayments;
  Duration delay;

  List<WorkerProfileModel> pendingWorkers;
  List<WorkerProfileModel> approvedWorkers;
  List<PublicWorkerProfileModel> publicWorkers;
  List<WorkBookingModel> bookings;
  List<WorkPaymentModel> payments;

  int profileCalls = 0;
  int saveCalls = 0;
  int availabilityCalls = 0;
  int publicSearchCalls = 0;
  int publicProfileCalls = 0;
  int createBookingCalls = 0;
  int getBookingCalls = 0;
  int listMyBookingsCalls = 0;
  int listMyWorkRequestsCalls = 0;
  int updateBookingStatusCalls = 0;
  int getPaymentCalls = 0;
  int markPaymentReceivedCalls = 0;
  String? lastPublicProfileId;
  String? lastBookingId;
  String? lastPaymentBookingId;
  String? lastConfirmationDetails;
  WorkBookingInput? lastBookingInput;
  WorkerProfileInput? lastInput;
  final List<({String bookingId, WorkerBookingAction action, String? reason})>
  bookingStatusCalls =
      <({String bookingId, WorkerBookingAction action, String? reason})>[];
  String? uploadedFileName;
  final List<({String workerId, WorkerAdminAction action, String? reason})>
  moderationCalls =
      <({String workerId, WorkerAdminAction action, String? reason})>[];
  final List<
    ({
      String? skill,
      String? locationQuery,
      int? minSalaryPaise,
      int? maxSalaryPaise,
      int page,
      int pageSize,
    })
  >
  publicSearchRequests =
      <
        ({
          String? skill,
          String? locationQuery,
          int? minSalaryPaise,
          int? maxSalaryPaise,
          int page,
          int pageSize,
        })
      >[];

  WorkerProfileModel? get storedProfile => _profile;

  Future<void> _wait() async {
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
  }

  @override
  Future<WorkerProfileModel?> getMyWorkerProfile() async {
    profileCalls++;
    await _wait();
    if (profileError != null) throw profileError!;
    return _profile;
  }

  @override
  Future<WorkerProfileModel> saveProfile(WorkerProfileInput input) async {
    saveCalls++;
    lastInput = input;
    await _wait();
    if (saveError != null) throw saveError!;
    final WorkerProfileModel? existing = _profile;
    if (existing != null &&
        existing.status == WorkerVerificationStatus.suspended) {
      throw StateError('Suspended profiles cannot be edited.');
    }
    final bool contentChanged =
        existing == null ||
        existing.fullName != input.fullName ||
        existing.mobileNumber != input.mobileNumber ||
        existing.primarySkill != input.primarySkill ||
        !_sameList(existing.additionalSkills, input.additionalSkills) ||
        existing.description != input.description ||
        existing.expectedDailySalaryPaise != input.expectedDailySalaryPaise ||
        existing.workLocation != input.workLocation ||
        existing.profilePhotoPath != input.profilePhotoPath ||
        existing.yearsExperience != input.yearsExperience;

    final WorkerVerificationStatus nextStatus;
    final String? nextReason;
    if (existing == null) {
      nextStatus = WorkerVerificationStatus.pending;
      nextReason = null;
    } else if (contentChanged &&
        (existing.status == WorkerVerificationStatus.approved ||
            existing.status == WorkerVerificationStatus.rejected)) {
      nextStatus = WorkerVerificationStatus.pending;
      nextReason = null;
    } else {
      nextStatus = existing.status;
      nextReason = existing.statusReason;
    }

    final WorkerProfileModel saved = WorkerProfileModel(
      id: existing?.id ?? 'w1',
      userId: existing?.userId ?? (currentUserId ?? 'u1'),
      fullName: input.fullName,
      mobileNumber: input.mobileNumber,
      primarySkill: input.primarySkill,
      additionalSkills: input.additionalSkills,
      description: input.description,
      expectedDailySalaryPaise: input.expectedDailySalaryPaise,
      workLocation: input.workLocation,
      profilePhotoPath: input.profilePhotoPath,
      yearsExperience: input.yearsExperience,
      isAvailable: input.isAvailable,
      status: nextStatus,
      statusReason: nextReason,
      createdAt: existing?.createdAt ?? DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 2),
    );
    _profile = saved;
    return saved;
  }

  @override
  Future<WorkerProfileModel> setAvailability({
    required bool isAvailable,
  }) async {
    availabilityCalls++;
    await _wait();
    if (availabilityError != null) throw availabilityError!;
    final WorkerProfileModel? current = _profile;
    if (current == null) {
      throw StateError('No worker profile to update.');
    }
    final WorkerProfileModel updated = current.copyWith(
      isAvailable: isAvailable,
    );
    _profile = updated;
    return updated;
  }

  @override
  Future<List<WorkerProfileModel>> listProfiles({
    Set<WorkerVerificationStatus>? statuses,
  }) async {
    await _wait();
    if (listError != null) throw listError!;
    final List<WorkerProfileModel> all = <WorkerProfileModel>[
      ...pendingWorkers,
      ...approvedWorkers,
    ];
    if (statuses == null) return all;
    return all
        .where((WorkerProfileModel w) => statuses.contains(w.status))
        .toList(growable: false);
  }

  @override
  Future<WorkerProfileModel> setWorkerStatus({
    required String workerId,
    required WorkerAdminAction action,
    String? reason,
  }) async {
    moderationCalls.add((workerId: workerId, action: action, reason: reason));
    await _wait();
    if (moderationError != null) throw moderationError!;
    final List<WorkerProfileModel> all = <WorkerProfileModel>[
      ...pendingWorkers,
      ...approvedWorkers,
    ];
    final WorkerProfileModel worker = all.firstWhere(
      (WorkerProfileModel w) => w.id == workerId,
    );
    final WorkerVerificationStatus next = action.targetStatus;
    final WorkerProfileModel updated = worker.copyWith(
      status: next,
      statusReason: action == WorkerAdminAction.approve ? null : reason,
    );
    pendingWorkers = pendingWorkers
        .where((WorkerProfileModel w) => w.id != workerId)
        .toList();
    approvedWorkers = approvedWorkers
        .where((WorkerProfileModel w) => w.id != workerId)
        .toList();
    if (next == WorkerVerificationStatus.approved) {
      approvedWorkers.add(updated);
    } else if (next == WorkerVerificationStatus.pending) {
      pendingWorkers.add(updated);
    }
    return updated;
  }

  @override
  Future<PublicWorkerSearchResult> searchPublicWorkers({
    String? skill,
    String? locationQuery,
    int? minSalaryPaise,
    int? maxSalaryPaise,
    int page = 0,
    int pageSize = 10,
  }) async {
    publicSearchCalls++;
    publicSearchRequests.add((
      skill: skill,
      locationQuery: locationQuery,
      minSalaryPaise: minSalaryPaise,
      maxSalaryPaise: maxSalaryPaise,
      page: page,
      pageSize: pageSize,
    ));
    await _wait();
    if (publicSearchError != null) throw publicSearchError!;

    final String normalizedSkill = skill?.trim() ?? '';
    final String normalizedLocation = locationQuery?.trim().toLowerCase() ?? '';
    final List<PublicWorkerProfileModel> filtered = publicWorkers
        .where((PublicWorkerProfileModel worker) {
          if (normalizedSkill.isNotEmpty &&
              worker.primarySkill != normalizedSkill &&
              !worker.additionalSkills.contains(normalizedSkill)) {
            return false;
          }
          if (normalizedLocation.isNotEmpty &&
              !worker.workLocation.toLowerCase().contains(normalizedLocation)) {
            return false;
          }
          if (minSalaryPaise != null &&
              worker.expectedDailySalaryPaise < minSalaryPaise) {
            return false;
          }
          if (maxSalaryPaise != null &&
              worker.expectedDailySalaryPaise > maxSalaryPaise) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    final int start = page * pageSize;
    if (start >= filtered.length || pageSize <= 0) {
      return PublicWorkerSearchResult.empty;
    }
    final int end = start + pageSize < filtered.length
        ? start + pageSize
        : filtered.length;
    return PublicWorkerSearchResult(
      workers: filtered.sublist(start, end),
      hasMore: end < filtered.length,
    );
  }

  @override
  Future<PublicWorkerProfileModel?> getPublicWorker(String id) async {
    publicProfileCalls++;
    lastPublicProfileId = id;
    await _wait();
    if (publicProfileError != null) throw publicProfileError!;
    for (final PublicWorkerProfileModel worker in publicWorkers) {
      if (worker.id == id) return worker;
    }
    return null;
  }

  String _nextBookingId() {
    int index = bookings.length + 1;
    while (bookings.any((WorkBookingModel b) => b.id == 'b$index')) {
      index++;
    }
    return 'b$index';
  }

  WorkPaymentModel _paymentFromBooking(WorkBookingModel booking) {
    return fakePayment(
      id: 'p_${booking.id}',
      bookingId: booking.id,
      customerId: booking.customerId,
      workerUserId: booking.workerUserId,
      amountPaise: booking.estimatedTotalPaise,
      paymentMethod: booking.paymentMethod,
    );
  }

  @override
  Future<WorkBookingModel> createBooking(WorkBookingInput input) async {
    createBookingCalls++;
    lastBookingInput = input;
    await _wait();
    if (createBookingError != null) throw createBookingError!;
    if (currentUserId == null) {
      throw const AuthFailureException(
        'Sign in again before creating a booking.',
      );
    }
    PublicWorkerProfileModel? worker;
    for (final PublicWorkerProfileModel item in publicWorkers) {
      if (item.id == input.workerProfileId) {
        worker = item;
        break;
      }
    }
    if (worker == null || !worker.isPubliclyAvailable) {
      throw const ValidationFailureException(
        'This worker is not currently available for booking.',
      );
    }
    final DateTime now = DateTime.utc(2026, 1, 2);
    final WorkBookingModel booking = WorkBookingModel(
      id: _nextBookingId(),
      customerId: currentUserId!,
      customerName: 'Test Customer',
      workerProfileId: worker.id,
      workerUserId: 'worker_user_${worker.id}',
      workerName: worker.fullName,
      workerPrimarySkill: worker.primarySkill,
      workDescription: input.workDescription,
      workLocation: input.workLocation,
      workDate: input.workDate,
      numberOfDays: input.numberOfDays,
      contactNumber: input.contactNumber,
      additionalInstructions: input.additionalInstructions,
      paymentMethod: input.paymentMethod,
      dailySalaryPaise: worker.expectedDailySalaryPaise,
      estimatedTotalPaise: worker.expectedDailySalaryPaise * input.numberOfDays,
      status: WorkerBookingStatus.pending,
      statusReason: null,
      createdAt: now,
      updatedAt: now,
    );
    bookings.add(booking);
    payments.add(_paymentFromBooking(booking));
    return booking;
  }

  @override
  Future<WorkBookingModel?> getBooking(String id) async {
    getBookingCalls++;
    lastBookingId = id;
    await _wait();
    if (bookingError != null) throw bookingError!;
    if (currentUserId == null) return null;
    for (final WorkBookingModel booking in bookings) {
      if (booking.id == id && booking.isParticipant(currentUserId)) {
        return booking;
      }
    }
    return null;
  }

  @override
  Future<List<WorkBookingListItem>> listMyBookings() async {
    listMyBookingsCalls++;
    await _wait();
    if (myBookingsError != null) throw myBookingsError!;
    return _listBookingsFor((String? userId, WorkBookingModel booking) {
      return booking.isCustomer(userId);
    });
  }

  @override
  Future<List<WorkBookingListItem>> listMyWorkRequests() async {
    listMyWorkRequestsCalls++;
    await _wait();
    if (myWorkRequestsError != null) throw myWorkRequestsError!;
    return _listBookingsFor((String? userId, WorkBookingModel booking) {
      return booking.isWorker(userId);
    });
  }

  List<WorkBookingListItem> _listBookingsFor(
    bool Function(String? userId, WorkBookingModel booking) belongsToRole,
  ) {
    if (currentUserId == null) return const <WorkBookingListItem>[];
    final List<WorkBookingModel> visible = bookings
        .where(
          (WorkBookingModel booking) => belongsToRole(currentUserId, booking),
        )
        .toList();
    visible.sort((WorkBookingModel a, WorkBookingModel b) {
      final int byCreated = b.createdAt.compareTo(a.createdAt);
      if (byCreated != 0) return byCreated;
      return a.id.compareTo(b.id);
    });
    return visible
        .map((WorkBookingModel booking) {
          final int paymentIndex = payments.indexWhere(
            (WorkPaymentModel payment) => payment.bookingId == booking.id,
          );
          WorkPaymentModel? payment;
          if (paymentIndex >= 0) {
            payment = payments[paymentIndex];
          } else if (autoCreatePayments) {
            payment = _paymentFromBooking(booking);
            payments.add(payment);
          }
          return WorkBookingListItem(booking: booking, payment: payment);
        })
        .toList(growable: false);
  }

  @override
  Future<WorkBookingModel> updateBookingStatus({
    required String bookingId,
    required WorkerBookingAction action,
    String? reason,
  }) async {
    updateBookingStatusCalls++;
    lastBookingId = bookingId;
    bookingStatusCalls.add((
      bookingId: bookingId,
      action: action,
      reason: reason,
    ));
    await _wait();
    if (bookingStatusError != null) throw bookingStatusError!;
    if (currentUserId == null) {
      throw const AuthFailureException('Sign in again before updating.');
    }
    if (action.requiresReason) {
      final String trimmed = reason?.trim() ?? '';
      if (trimmed.isEmpty) {
        throw const ValidationFailureException(
          'Enter a reason for rejecting this request.',
        );
      }
      if (trimmed.length > 500) {
        throw const ValidationFailureException(
          'Use 500 characters or fewer for the reason.',
        );
      }
    }
    final int index = bookings.indexWhere(
      (WorkBookingModel b) => b.id == bookingId,
    );
    if (index < 0) {
      throw const NotFoundException('That record could not be found.');
    }
    final WorkBookingModel current = bookings[index];
    if (!current.isParticipant(currentUserId)) {
      throw const PermissionDeniedException();
    }
    if (current.isCustomer(currentUserId)) {
      if (!(current.status == WorkerBookingStatus.pending &&
          action == WorkerBookingAction.cancel)) {
        throw const ValidationFailureException(
          'Customer can only cancel a pending booking.',
        );
      }
    } else if (current.isWorker(currentUserId)) {
      final bool allowed =
          ((current.status == WorkerBookingStatus.pending &&
              (action == WorkerBookingAction.accept ||
                  action == WorkerBookingAction.reject)) ||
          (current.status == WorkerBookingStatus.accepted &&
              action == WorkerBookingAction.start) ||
          (current.status == WorkerBookingStatus.inProgress &&
              action == WorkerBookingAction.complete));
      if (!allowed) {
        throw const ValidationFailureException(
          'Invalid booking status transition.',
        );
      }
    }
    final WorkBookingModel updated = current.copyWith(
      status: action.targetStatus,
      statusReason: action.requiresReason ? reason!.trim() : null,
      updatedAt: DateTime.utc(2026, 1, 3),
    );
    bookings[index] = updated;
    return updated;
  }

  @override
  Future<WorkPaymentModel?> getPayment(String bookingId) async {
    getPaymentCalls++;
    lastPaymentBookingId = bookingId;
    await _wait();
    if (paymentError != null) throw paymentError!;
    if (currentUserId == null) return null;

    final int existingIndex = payments.indexWhere(
      (WorkPaymentModel p) => p.bookingId == bookingId,
    );
    if (existingIndex >= 0) {
      final WorkPaymentModel payment = payments[existingIndex];
      return payment.isParticipant(currentUserId) ? payment : null;
    }
    if (!autoCreatePayments) return null;

    final int bookingIndex = bookings.indexWhere(
      (WorkBookingModel b) => b.id == bookingId,
    );
    if (bookingIndex < 0) return null;
    final WorkBookingModel booking = bookings[bookingIndex];
    if (!booking.isParticipant(currentUserId)) return null;
    final WorkPaymentModel derived = _paymentFromBooking(booking);
    payments.add(derived);
    return derived;
  }

  @override
  Future<WorkPaymentModel> markPaymentReceived({
    required String bookingId,
    String? confirmationDetails,
  }) async {
    markPaymentReceivedCalls++;
    lastPaymentBookingId = bookingId;
    lastConfirmationDetails = confirmationDetails;
    await _wait();
    if (paymentUpdateError != null) throw paymentUpdateError!;
    if (currentUserId == null) {
      throw const AuthFailureException(
        'Sign in again before updating this payment.',
      );
    }
    final String details = confirmationDetails?.trim() ?? '';
    if (details.length > 500) {
      throw const ValidationFailureException(
        'Use 500 characters or fewer for the payment note.',
      );
    }

    int index = payments.indexWhere(
      (WorkPaymentModel p) => p.bookingId == bookingId,
    );
    if (index < 0 && autoCreatePayments) {
      final int bookingIndex = bookings.indexWhere(
        (WorkBookingModel b) => b.id == bookingId,
      );
      if (bookingIndex >= 0) {
        payments.add(_paymentFromBooking(bookings[bookingIndex]));
        index = payments.length - 1;
      }
    }
    if (index < 0) {
      throw const NotFoundException(
        'Payment record could not be found or cannot be updated.',
      );
    }
    final WorkPaymentModel current = payments[index];
    if (current.workerUserId != currentUserId) {
      throw const PermissionDeniedException();
    }
    if (current.status == WorkerPaymentStatus.received) {
      throw const ValidationFailureException(
        'Payment is already marked as received.',
      );
    }
    if (current.status != WorkerPaymentStatus.pending) {
      throw const ValidationFailureException(
        'Payment can only move from PENDING to RECEIVED.',
      );
    }

    final DateTime now = DateTime.utc(2026, 1, 4, 10, 30);
    final WorkPaymentModel updated = current.copyWith(
      status: WorkerPaymentStatus.received,
      receivedAt: now,
      receivedBy: currentUserId,
      confirmationDetails: details.isEmpty ? null : details,
      updatedAt: now,
    );
    payments[index] = updated;
    return updated;
  }

  @override
  Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    uploadedFileName = fileName;
    return '${currentUserId ?? 'u1'}/$fileName';
  }

  @override
  String getPublicPhotoUrl(String storagePath) =>
      'https://example.test/work-hire-photos/$storagePath';
}
