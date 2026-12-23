/// Booking lifecycle for `public.work_bookings`.
///
/// Mirrors the `status` CHECK constraint and the transition guard trigger in
/// `supabase/manual/work_hire_setup.sql`. [unknown] is the safe fallback for
/// any value this build does not recognise, so a newer server value can never
/// be mistaken for an actionable booking.
enum WorkerBookingStatus {
  pending('PENDING', 'Pending'),
  accepted('ACCEPTED', 'Accepted'),
  rejected('REJECTED', 'Rejected'),
  inProgress('IN_PROGRESS', 'In progress'),
  completed('COMPLETED', 'Completed'),
  cancelled('CANCELLED', 'Cancelled'),
  unknown('UNKNOWN', 'Unknown');

  const WorkerBookingStatus(this.dbValue, this.label);

  /// Exact value stored in the database.
  final String dbValue;

  /// Short label for badges and status rows.
  final String label;

  /// Parses a database value, returning [unknown] for null/unrecognised input.
  static WorkerBookingStatus fromDb(String? value) {
    if (value == null) return WorkerBookingStatus.unknown;
    for (final WorkerBookingStatus status in values) {
      if (status.dbValue == value) return status;
    }
    return WorkerBookingStatus.unknown;
  }

  /// Whether no further user lifecycle action is expected.
  bool get isTerminal =>
      this == WorkerBookingStatus.rejected ||
      this == WorkerBookingStatus.completed ||
      this == WorkerBookingStatus.cancelled ||
      this == WorkerBookingStatus.unknown;

  /// Plain-language explanation shown on the booking detail screen.
  String get description => switch (this) {
    WorkerBookingStatus.pending =>
      'Waiting for the worker to accept or reject this request.',
    WorkerBookingStatus.accepted =>
      'The worker accepted this request. Work has not started yet.',
    WorkerBookingStatus.rejected => 'The worker rejected this request.',
    WorkerBookingStatus.inProgress => 'Work is currently in progress.',
    WorkerBookingStatus.completed => 'Work has been completed.',
    WorkerBookingStatus.cancelled => 'This booking was cancelled.',
    WorkerBookingStatus.unknown =>
      'We could not read this booking status. Refresh to try again.',
  };
}
