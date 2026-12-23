import 'dart:typed_data';

import '../../domain/work_booking_input.dart';
import '../../domain/worker_booking_action.dart';
import '../../domain/worker_profile_input.dart';
import '../../domain/worker_verification_status.dart';
import '../models/public_worker_profile_model.dart';
import '../models/public_worker_search_result.dart';
import '../models/work_booking_list_item.dart';
import '../models/work_booking_model.dart';
import '../models/work_payment_model.dart';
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

  /// Creates a hire request against a public worker.
  ///
  /// Customer identity, worker snapshots, daily salary, estimated total and
  /// initial `PENDING` status are filled by database triggers. The matching
  /// `work_payments` row is created automatically by the database as well.
  Future<WorkBookingModel> createBooking(WorkBookingInput input);

  /// Loads a booking visible to the signed-in participant, or null when it
  /// does not exist or is hidden by row-level security.
  Future<WorkBookingModel?> getBooking(String id);

  /// Customer-side booking list, newest first, with each booking's payment.
  Future<List<WorkBookingListItem>> listMyBookings();

  /// Worker-side incoming request list, newest first, with each payment.
  Future<List<WorkBookingListItem>> listMyWorkRequests();

  /// Applies a guarded lifecycle transition to a booking.
  ///
  /// [reason] is required for [WorkerBookingAction.reject] and ignored for
  /// other actions. Ownership, allowed transition and snapshot immutability
  /// are enforced by the database trigger and RLS policies.
  Future<WorkBookingModel> updateBookingStatus({
    required String bookingId,
    required WorkerBookingAction action,
    String? reason,
  });

  /// Loads the payment record for a booking visible to the signed-in
  /// participant, or null when it does not exist or is hidden by RLS.
  Future<WorkPaymentModel?> getPayment(String bookingId);

  /// Marks a pending booking payment as received for the assigned worker.
  ///
  /// Only `status` and optional `confirmation_details` are written. Amount,
  /// method, participants and receipt metadata are enforced by the database
  /// trigger and RLS policies.
  Future<WorkPaymentModel> markPaymentReceived({
    required String bookingId,
    String? confirmationDetails,
  });

  /// Uploads a public profile photo into the caller's own storage folder and
  /// returns the storage path inside the `work-hire-photos` bucket.
  Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  });

  /// Public URL for a stored profile photo path.
  String getPublicPhotoUrl(String storagePath);
}
