import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_verification_status.dart';

void main() {
  group('PublicWorkerProfileModel', () {
    test('parses a safe worker_public_profiles row', () {
      final PublicWorkerProfileModel profile =
          PublicWorkerProfileModel.fromJson(<String, dynamic>{
            'id': 'w1',
            'full_name': 'Ravi Kumar',
            'primary_skill': 'Electrician',
            'additional_skills': <String>['Plumber', 'Painter'],
            'description': 'Synthetic description for wiring work.',
            'expected_daily_salary_paise': 80000,
            'work_location': 'Chennai',
            'profile_photo_path': 'u1/123.jpg',
            'years_experience': 5,
            'is_available': true,
            'verification_status': 'APPROVED',
            'created_at': '2026-01-01T09:00:00Z',
            'updated_at': '2026-01-02T10:00:00Z',
          });

      expect(profile.id, 'w1');
      expect(profile.fullName, 'Ravi Kumar');
      expect(profile.primarySkill, 'Electrician');
      expect(profile.additionalSkills, <String>['Plumber', 'Painter']);
      expect(profile.description, 'Synthetic description for wiring work.');
      expect(profile.expectedDailySalaryPaise, 80000);
      expect(profile.workLocation, 'Chennai');
      expect(profile.profilePhotoPath, 'u1/123.jpg');
      expect(profile.yearsExperience, 5);
      expect(profile.isAvailable, isTrue);
      expect(profile.status, WorkerVerificationStatus.approved);
      expect(profile.isVerified, isTrue);
      expect(profile.isPubliclyAvailable, isTrue);
      expect(profile.createdAt, DateTime.utc(2026, 1, 1, 9));
      expect(profile.updatedAt, DateTime.utc(2026, 1, 2, 10));
    });

    test('tolerates missing optional fields and unknown status', () {
      final PublicWorkerProfileModel profile =
          PublicWorkerProfileModel.fromJson(<String, dynamic>{
            'id': 'w2',
            'verification_status': 'SOMETHING_NEW',
            'created_at': 'not-a-date',
          });

      expect(profile.fullName, '');
      expect(profile.primarySkill, '');
      expect(profile.additionalSkills, isEmpty);
      expect(profile.description, '');
      expect(profile.expectedDailySalaryPaise, 0);
      expect(profile.workLocation, '');
      expect(profile.profilePhotoPath, isNull);
      expect(profile.yearsExperience, isNull);
      expect(profile.isAvailable, isFalse);
      expect(profile.status, WorkerVerificationStatus.unknown);
      expect(profile.isVerified, isFalse);
      expect(profile.isPubliclyAvailable, isFalse);
    });

    test('approved but unavailable profile is not publicly available', () {
      final PublicWorkerProfileModel profile =
          PublicWorkerProfileModel.fromJson(<String, dynamic>{
            'id': 'w3',
            'is_available': false,
            'verification_status': 'APPROVED',
          });

      expect(profile.isVerified, isTrue);
      expect(profile.isPubliclyAvailable, isFalse);
    });
  });
}
