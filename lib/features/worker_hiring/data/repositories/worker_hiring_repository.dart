import 'dart:typed_data';

import '../../domain/worker_profile_input.dart';
import '../../domain/worker_verification_status.dart';
import '../models/public_worker_profile_model.dart';
import '../models/public_worker_search_result.dart';
import '../models/worker_profile_model.dart';

/// Contract for Work Hire data access.
///
/// Every method is backed by row-level security and the `work_hire_*` triggers
/// in `supabase/manual/work_hire_setup.sql`; the client never decides
/// verification status, ownership or review metadata.
abstract class WorkerHiringRepository {
  /// Auth user id of the signed-in account, or null when signed out.
  String? get currentUserId;

  /// The signed-in user's own worker profile, or null if none exists yet.
  Future<WorkerProfileModel?> getMyWorkerProfile();

  /// Creates or updates the signed-in worker's own profile.
  ///
  /// Inserts start as `PENDING`; editing an approved/rejected profile resets
  /// it to `PENDING` through the database trigger.
  Future<WorkerProfileModel> saveProfile(WorkerProfileInput input);

  /// Toggles availability for the signed-in worker's own profile.
  Future<WorkerProfileModel> setAvailability({required bool isAvailable});

  /// Admin verification queue, filtered by status when provided.
  Future<List<WorkerProfileModel>> listProfiles({
    Set<WorkerVerificationStatus>? statuses,
  });

  /// Admin moderation: approve, reject or suspend a worker profile.
  Future<WorkerProfileModel> setWorkerStatus({
    required String workerId,
    required WorkerAdminAction action,
    String? reason,
  });

  /// Searches the safe `public.worker_public_profiles` view.
  ///
  /// [page] is zero-based. Only approved, available workers are returned and
  /// salary bounds are inclusive integer paise. [skill] matches either the
  /// primary skill or one of the additional skills.
  Future<PublicWorkerSearchResult> searchPublicWorkers({
    String? skill,
    String? locationQuery,
    int? minSalaryPaise,
    int? maxSalaryPaise,
    int page = 0,
    int pageSize = 10,
  });

  /// Loads one public worker profile, or null when not publicly listed.
  Future<PublicWorkerProfileModel?> getPublicWorker(String id);

  /// Uploads a public profile photo into the caller's own storage folder and
  /// returns the storage path inside the `work-hire-photos` bucket.
  Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  });

  /// Public URL for a stored profile photo path.
  String getPublicPhotoUrl(String storagePath);
}
