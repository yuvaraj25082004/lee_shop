/// Filters applied to the public Work Hire worker search.
///
/// Salary bounds are integer paise, never rupees as floating point values.
class WorkerSearchQuery {
  const WorkerSearchQuery({
    this.skill,
    this.locationQuery,
    this.minSalaryPaise,
    this.maxSalaryPaise,
  });

  /// One of `kWorkerPrimarySkills`, matched against primary/additional skills.
  final String? skill;

  /// Free-text location match against the worker's work location.
  final String? locationQuery;

  /// Inclusive minimum expected daily salary, in integer paise.
  final int? minSalaryPaise;

  /// Inclusive maximum expected daily salary, in integer paise.
  final int? maxSalaryPaise;

  bool get hasFilters =>
      (skill != null && skill!.isNotEmpty) ||
      (locationQuery != null && locationQuery!.isNotEmpty) ||
      minSalaryPaise != null ||
      maxSalaryPaise != null;

  @override
  bool operator ==(Object other) {
    return other is WorkerSearchQuery &&
        other.skill == skill &&
        other.locationQuery == locationQuery &&
        other.minSalaryPaise == minSalaryPaise &&
        other.maxSalaryPaise == maxSalaryPaise;
  }

  @override
  int get hashCode =>
      Object.hash(skill, locationQuery, minSalaryPaise, maxSalaryPaise);
}
