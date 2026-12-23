// ignore_for_file: prefer_initializing_formals

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/work_booking_input.dart';
import '../../domain/worker_booking_action.dart';
import '../../domain/worker_profile_input.dart';
import '../../domain/worker_skills.dart';
import '../../domain/worker_verification_status.dart';
import '../models/public_worker_profile_model.dart';
import '../models/public_worker_search_result.dart';
import '../models/work_booking_list_item.dart';
import '../models/work_booking_model.dart';
import '../models/work_payment_model.dart';
import '../models/worker_profile_model.dart';
import 'worker_hiring_repository.dart';

/// Supabase implementation of [WorkerHiringRepository].
///
/// Talks directly to `public.worker_profiles` (RLS-protected) and the
/// `work-hire-photos` bucket created by `supabase/manual/work_hire_setup.sql`.
/// Verification status, ownership, price snapshots and review metadata are
/// enforced by database triggers, not by this client.
class SupabaseWorkerHiringRepository implements WorkerHiringRepository {
  SupabaseWorkerHiringRepository({required SupabaseClient client})
    : _client = client;

  final SupabaseClient _client;

  static const String _profilesTable = 'worker_profiles';
  static const String _publicProfilesView = 'worker_public_profiles';
  static const String _bookingsTable = 'work_bookings';
  static const String _paymentsTable = 'work_payments';
  static const String _photoBucket = 'work-hire-photos';
  static const String _publicColumns =
      'id, full_name, primary_skill, additional_skills, description, '
      'expected_daily_salary_paise, work_location, profile_photo_path, '
      'years_experience, is_available, verification_status, created_at, '
      'updated_at';
  static const String _bookingColumns =
      'id, customer_id, customer_name, worker_profile_id, worker_user_id, '
      'worker_name, worker_primary_skill, work_description, work_location, '
      'work_date, number_of_days, contact_number, additional_instructions, '
      'payment_method, daily_salary_paise, estimated_total_paise, status, '
      'status_reason, created_at, updated_at';
  static const String _paymentColumns =
      'id, booking_id, customer_id, worker_user_id, amount_paise, '
      'payment_method, status, received_at, received_by, '
      'confirmation_details, created_at, updated_at';
  static final RegExp _mobilePattern = RegExp(r'^[6-9][0-9]{9}$');

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<WorkerProfileModel?> getMyWorkerProfile() async {
    final String? userId = currentUserId;
    if (userId == null) return null;
    final Map<String, dynamic>? row = await _client
        .from(_profilesTable)
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (row == null) return null;
    return WorkerProfileModel.fromJson(row);
  }

  @override
  Future<WorkerProfileModel> saveProfile(WorkerProfileInput input) async {
    final String userId = _requireUserId();
    final Map<String, dynamic>? existing = await _client
        .from(_profilesTable)
        .select('id')
        .eq('user_id', userId)
        .maybeSingle();
    final Map<String, dynamic> row;
    if (existing == null) {
      row = await _client
          .from(_profilesTable)
          .insert(input.toRow())
          .select()
          .single();
    } else {
      row = await _client
          .from(_profilesTable)
          .update(input.toRow())
          .eq('id', existing['id'] as String)
          .select()
          .single();
    }
    return WorkerProfileModel.fromJson(row);
  }

  @override
  Future<WorkerProfileModel> setAvailability({
    required bool isAvailable,
  }) async {
    final String userId = _requireUserId();
    final Map<String, dynamic> row = await _client
        .from(_profilesTable)
        .update(<String, dynamic>{'is_available': isAvailable})
        .eq('user_id', userId)
        .select()
        .single();
    return WorkerProfileModel.fromJson(row);
  }

  @override
  Future<List<WorkerProfileModel>> listProfiles({
    Set<WorkerVerificationStatus>? statuses,
  }) async {
    final Set<WorkerVerificationStatus> filter =
        statuses ??
        <WorkerVerificationStatus>{
          WorkerVerificationStatus.pending,
          WorkerVerificationStatus.approved,
        };
    var query = _client.from(_profilesTable).select();
    if (filter.isNotEmpty) {
      query = query.inFilter(
        'verification_status',
        filter.map((s) => s.dbValue).toList(growable: false),
      );
    }
    final List<dynamic> rows = await query.order('created_at', ascending: true);
    return rows
        .cast<Map<String, dynamic>>()
        .map(WorkerProfileModel.fromJson)
        .toList(growable: false);
  }

  @override
  Future<WorkerProfileModel> setWorkerStatus({
    required String workerId,
    required WorkerAdminAction action,
    String? reason,
  }) async {
    final Map<String, dynamic> row = await _client
        .from(_profilesTable)
        .update(<String, dynamic>{
          'verification_status': action.targetStatus.dbValue,
          'status_reason': action == WorkerAdminAction.approve ? null : reason,
        })
        .eq('id', workerId)
        .select()
        .single();
    return WorkerProfileModel.fromJson(row);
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
    if (page < 0) {
      throw const ValidationFailureException('Invalid search page.');
    }
    if (pageSize < 1 || pageSize > 50) {
      throw const ValidationFailureException('Invalid search page size.');
    }
    if (minSalaryPaise != null && minSalaryPaise < 0) {
      throw const ValidationFailureException('Invalid minimum daily salary.');
    }
    if (maxSalaryPaise != null && maxSalaryPaise < 0) {
      throw const ValidationFailureException('Invalid maximum daily salary.');
    }
    if (minSalaryPaise != null &&
        maxSalaryPaise != null &&
        minSalaryPaise > maxSalaryPaise) {
      throw const ValidationFailureException(
        'Minimum salary cannot be more than maximum salary.',
      );
    }

    var query = _client.from(_publicProfilesView).select(_publicColumns);

    final String trimmedSkill = skill?.trim() ?? '';
    if (trimmedSkill.isNotEmpty) {
      if (!kWorkerPrimarySkills.contains(trimmedSkill)) {
        throw const ValidationFailureException('Choose a valid skill.');
      }
      // Skills are from the fixed allow-list above (letters/spaces only), so
      // they are safe to embed in the PostgREST logical filter expression.
      query = query.or(
        'primary_skill.eq.$trimmedSkill,'
        'additional_skills.cs.{$trimmedSkill}',
      );
    }

    final String trimmedLocation = locationQuery?.trim() ?? '';
    if (trimmedLocation.isNotEmpty) {
      query = query.ilike('work_location', '%$trimmedLocation%');
    }
    if (minSalaryPaise != null) {
      query = query.gte('expected_daily_salary_paise', minSalaryPaise);
    }
    if (maxSalaryPaise != null) {
      query = query.lte('expected_daily_salary_paise', maxSalaryPaise);
    }

    final int from = page * pageSize;
    // Request one extra row to detect a next page without a count query.
    final int to = from + pageSize;
    final List<dynamic> rows = await query
        .order('updated_at', ascending: false)
        .order('id', ascending: true)
        .range(from, to);

    final bool hasMore = rows.length > pageSize;
    final Iterable<dynamic> pageRows = hasMore ? rows.take(pageSize) : rows;
    final List<PublicWorkerProfileModel> workers = pageRows
        .cast<Map<String, dynamic>>()
        .map(PublicWorkerProfileModel.fromJson)
        .toList(growable: false);
    return PublicWorkerSearchResult(workers: workers, hasMore: hasMore);
  }

  @override
  Future<PublicWorkerProfileModel?> getPublicWorker(String id) async {
    final String workerId = id.trim();
    if (workerId.isEmpty) return null;
    final Map<String, dynamic>? row = await _client
        .from(_publicProfilesView)
        .select(_publicColumns)
        .eq('id', workerId)
        .maybeSingle();
    if (row == null) return null;
    return PublicWorkerProfileModel.fromJson(row);
  }

  @override
  Future<WorkBookingModel> createBooking(WorkBookingInput input) async {
    _requireUserId();
    final String description = input.workDescription.trim();
    if (description.length < 5 || description.length > 1000) {
      throw const ValidationFailureException(
        'Describe the work in 5 to 1000 characters.',
      );
    }
    final String location = input.workLocation.trim();
    if (location.length < 2 || location.length > 200) {
      throw const ValidationFailureException(
        'Enter a work location between 2 and 200 characters.',
      );
    }
    if (input.numberOfDays < 1 || input.numberOfDays > 30) {
      throw const ValidationFailureException(
        'Number of days must be between 1 and 30.',
      );
    }
    if (!_mobilePattern.hasMatch(input.contactNumber)) {
      throw const ValidationFailureException(
        'Enter a valid 10-digit mobile number.',
      );
    }
    final String instructions = input.additionalInstructions?.trim() ?? '';
    if (instructions.length > 1000) {
      throw const ValidationFailureException(
        'Use 1000 characters or fewer for additional instructions.',
      );
    }
    if (!input.paymentMethod.isSelectable) {
      throw const ValidationFailureException('Choose Cash or UPI.');
    }
    if (input.workerProfileId.trim().isEmpty) {
      throw const ValidationFailureException('Worker not found.');
    }

    try {
      final Map<String, dynamic> row = await _client
          .from(_bookingsTable)
          .insert(input.toRow())
          .select(_bookingColumns)
          .single();
      return WorkBookingModel.fromJson(row);
    } on PostgrestException catch (error) {
      // Unique index prevents duplicate active bookings for the same customer
      // + worker + work date. Replace the raw constraint text with clear copy.
      if (error.code == '23505') {
        throw const ValidationFailureException(
          'You already have an active booking for this worker on that date.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<WorkBookingModel?> getBooking(String id) async {
    if (currentUserId == null) return null;
    final String bookingId = id.trim();
    if (bookingId.isEmpty) return null;
    final Map<String, dynamic>? row = await _client
        .from(_bookingsTable)
        .select(_bookingColumns)
        .eq('id', bookingId)
        .maybeSingle();
    if (row == null) return null;
    return WorkBookingModel.fromJson(row);
  }

  @override
  Future<List<WorkBookingListItem>> listMyBookings() =>
      _listBookingsFor('customer_id');

  @override
  Future<List<WorkBookingListItem>> listMyWorkRequests() =>
      _listBookingsFor('worker_user_id');

  Future<List<WorkBookingListItem>> _listBookingsFor(String roleColumn) async {
    final String? userId = currentUserId;
    if (userId == null) return const <WorkBookingListItem>[];

    final List<dynamic> rows = await _client
        .from(_bookingsTable)
        .select(_bookingColumns)
        .eq(roleColumn, userId)
        .order('created_at', ascending: false)
        .order('id', ascending: true);
    final List<WorkBookingModel> bookings = rows
        .cast<Map<String, dynamic>>()
        .map(WorkBookingModel.fromJson)
        .toList(growable: false);
    if (bookings.isEmpty) return const <WorkBookingListItem>[];

    final List<String> bookingIds = bookings
        .map((WorkBookingModel booking) => booking.id)
        .where((String id) => id.isNotEmpty)
        .toList(growable: false);
    Map<String, WorkPaymentModel> paymentsByBookingId =
        const <String, WorkPaymentModel>{};
    if (bookingIds.isNotEmpty) {
      final List<dynamic> paymentRows = await _client
          .from(_paymentsTable)
          .select(_paymentColumns)
          .inFilter('booking_id', bookingIds);
      final Map<String, WorkPaymentModel> loaded = <String, WorkPaymentModel>{};
      for (final Map<String, dynamic> row
          in paymentRows.cast<Map<String, dynamic>>()) {
        final WorkPaymentModel payment = WorkPaymentModel.fromJson(row);
        if (payment.bookingId.isNotEmpty) {
          loaded[payment.bookingId] = payment;
        }
      }
      paymentsByBookingId = loaded;
    }

    return bookings
        .map(
          (WorkBookingModel booking) => WorkBookingListItem(
            booking: booking,
            payment: paymentsByBookingId[booking.id],
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<WorkBookingModel> updateBookingStatus({
    required String bookingId,
    required WorkerBookingAction action,
    String? reason,
  }) async {
    _requireUserId();
    final String id = bookingId.trim();
    if (id.isEmpty) {
      throw const ValidationFailureException('Booking not found.');
    }

    String? statusReason;
    if (action.requiresReason) {
      final String trimmedReason = reason?.trim() ?? '';
      if (trimmedReason.isEmpty) {
        throw const ValidationFailureException(
          'Enter a reason for rejecting this request.',
        );
      }
      if (trimmedReason.length > 500) {
        throw const ValidationFailureException(
          'Use 500 characters or fewer for the reason.',
        );
      }
      statusReason = trimmedReason;
    }

    final Map<String, dynamic> row = await _client
        .from(_bookingsTable)
        .update(<String, dynamic>{
          'status': action.targetStatusValue,
          'status_reason': statusReason,
        })
        .eq('id', id)
        .select(_bookingColumns)
        .single();
    return WorkBookingModel.fromJson(row);
  }

  @override
  Future<WorkPaymentModel?> getPayment(String bookingId) async {
    if (currentUserId == null) return null;
    final String id = bookingId.trim();
    if (id.isEmpty) return null;
    final Map<String, dynamic>? row = await _client
        .from(_paymentsTable)
        .select(_paymentColumns)
        .eq('booking_id', id)
        .maybeSingle();
    if (row == null) return null;
    return WorkPaymentModel.fromJson(row);
  }

  @override
  Future<WorkPaymentModel> markPaymentReceived({
    required String bookingId,
    String? confirmationDetails,
  }) async {
    _requireUserId('Sign in again before updating this payment.');
    final String id = bookingId.trim();
    if (id.isEmpty) {
      throw const ValidationFailureException('Payment record not found.');
    }
    final String details = confirmationDetails?.trim() ?? '';
    if (details.length > 500) {
      throw const ValidationFailureException(
        'Use 500 characters or fewer for the payment note.',
      );
    }

    try {
      final Map<String, dynamic> row = await _client
          .from(_paymentsTable)
          .update(<String, dynamic>{
            'status': 'RECEIVED',
            'confirmation_details': details.isEmpty ? null : details,
          })
          .eq('booking_id', id)
          .select(_paymentColumns)
          .single();
      return WorkPaymentModel.fromJson(row);
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST116') {
        throw const NotFoundException(
          'Payment record could not be found or cannot be updated.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<String> uploadProfilePhoto({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final String userId = _requireUserId();
    final String ext = fileName.contains('.')
        ? fileName.substring(fileName.lastIndexOf('.')).toLowerCase()
        : '.jpg';
    final String path = '$userId/${DateTime.now().millisecondsSinceEpoch}$ext';
    final String contentType = switch (ext) {
      '.png' => 'image/png',
      '.webp' => 'image/webp',
      _ => 'image/jpeg',
    };
    await _client.storage
        .from(_photoBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    return path;
  }

  @override
  String getPublicPhotoUrl(String storagePath) {
    return _client.storage.from(_photoBucket).getPublicUrl(storagePath);
  }

  String _requireUserId([
    String message = 'Sign in again before saving your worker profile.',
  ]) {
    final String? userId = currentUserId;
    if (userId == null) {
      throw AuthFailureException(message);
    }
    return userId;
  }
}
