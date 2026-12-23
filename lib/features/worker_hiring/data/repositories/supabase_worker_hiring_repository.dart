// ignore_for_file: prefer_initializing_formals

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/worker_profile_input.dart';
import '../../domain/worker_skills.dart';
import '../../domain/worker_verification_status.dart';
import '../models/public_worker_profile_model.dart';
import '../models/public_worker_search_result.dart';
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
  static const String _photoBucket = 'work-hire-photos';
  static const String _publicColumns =
      'id, full_name, primary_skill, additional_skills, description, '
      'expected_daily_salary_paise, work_location, profile_photo_path, '
      'years_experience, is_available, verification_status, created_at, '
      'updated_at';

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

  String _requireUserId() {
    final String? userId = currentUserId;
    if (userId == null) {
      throw const AuthFailureException(
        'Sign in again before saving your worker profile.',
      );
    }
    return userId;
  }
}
