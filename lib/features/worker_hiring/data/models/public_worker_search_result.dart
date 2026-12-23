import 'public_worker_profile_model.dart';

/// One page of approved, available public worker profiles.
class PublicWorkerSearchResult {
  const PublicWorkerSearchResult({
    required this.workers,
    required this.hasMore,
  });

  static const PublicWorkerSearchResult empty = PublicWorkerSearchResult(
    workers: <PublicWorkerProfileModel>[],
    hasMore: false,
  );

  final List<PublicWorkerProfileModel> workers;

  /// Whether at least one more page exists after this page.
  final bool hasMore;
}
