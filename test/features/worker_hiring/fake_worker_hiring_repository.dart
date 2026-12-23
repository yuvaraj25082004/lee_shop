// ignore_for_file: prefer_initializing_formals

import 'dart:typed_data';

import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_search_result.dart';
import 'package:lee_shop/features/worker_hiring/data/models/worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/data/repositories/worker_hiring_repository.dart';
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
    this.delay = Duration.zero,
    List<WorkerProfileModel>? pending,
    List<WorkerProfileModel>? approved,
    List<PublicWorkerProfileModel>? publicWorkers,
  }) : _profile = profile,
       pendingWorkers = pending ?? <WorkerProfileModel>[],
       approvedWorkers = approved ?? <WorkerProfileModel>[],
       publicWorkers = publicWorkers ?? const <PublicWorkerProfileModel>[];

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
  Duration delay;

  List<WorkerProfileModel> pendingWorkers;
  List<WorkerProfileModel> approvedWorkers;
  List<PublicWorkerProfileModel> publicWorkers;

  int profileCalls = 0;
  int saveCalls = 0;
  int availabilityCalls = 0;
  int publicSearchCalls = 0;
  int publicProfileCalls = 0;
  String? lastPublicProfileId;
  WorkerProfileInput? lastInput;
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
