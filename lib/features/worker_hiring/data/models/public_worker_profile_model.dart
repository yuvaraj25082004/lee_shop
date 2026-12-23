import '../../domain/worker_verification_status.dart';

/// A safe public worker profile from `public.worker_public_profiles`.
///
/// The view exposes only approved, available workers and omits the mobile
/// number, user id, review metadata and all customer data. Parsing is
/// defensive: missing optional fields never throw and an unrecognised status
/// becomes [WorkerVerificationStatus.unknown].
class PublicWorkerProfileModel {
  const PublicWorkerProfileModel({
    required this.id,
    required this.fullName,
    required this.primarySkill,
    this.additionalSkills = const <String>[],
    required this.description,
    required this.expectedDailySalaryPaise,
    required this.workLocation,
    this.profilePhotoPath,
    this.yearsExperience,
    required this.isAvailable,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String fullName;
  final String primarySkill;
  final List<String> additionalSkills;
  final String description;

  /// Integer paise.
  final int expectedDailySalaryPaise;
  final String workLocation;

  /// Storage path inside the `work-hire-photos` bucket.
  final String? profilePhotoPath;
  final int? yearsExperience;
  final bool isAvailable;
  final WorkerVerificationStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Whether the worker has been approved by an administrator.
  bool get isVerified => status.isPublic;

  /// Whether this profile may be shown as an available public worker.
  bool get isPubliclyAvailable => status.isPublic && isAvailable;

  factory PublicWorkerProfileModel.fromJson(Map<String, dynamic> json) {
    return PublicWorkerProfileModel(
      id: json['id'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      primarySkill: json['primary_skill'] as String? ?? '',
      additionalSkills: _stringList(json['additional_skills']),
      description: json['description'] as String? ?? '',
      expectedDailySalaryPaise:
          (json['expected_daily_salary_paise'] as num?)?.toInt() ?? 0,
      workLocation: json['work_location'] as String? ?? '',
      profilePhotoPath: json['profile_photo_path'] as String?,
      yearsExperience: (json['years_experience'] as num?)?.toInt(),
      isAvailable: json['is_available'] as bool? ?? false,
      status: WorkerVerificationStatus.fromDb(
        json['verification_status'] as String?,
      ),
      createdAt: _parseDate(json['created_at']) ?? DateTime.now(),
      updatedAt: _parseDate(json['updated_at']) ?? DateTime.now(),
    );
  }

  static DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    return value.whereType<String>().toList(growable: false);
  }
}
