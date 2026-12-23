/// Payment tracking status for `public.work_payments`.
///
/// Mirrors the `status` CHECK constraint and the payment guard trigger in
/// `supabase/manual/work_hire_setup.sql`. Payment status is independent of the
/// booking lifecycle. [unknown] is the safe fallback so a newer server value
/// can never be treated as an actionable payment.
enum WorkerPaymentStatus {
  pending('PENDING', 'Payment pending'),
  received('RECEIVED', 'Payment received'),
  unknown('UNKNOWN', 'Payment unknown');

  const WorkerPaymentStatus(this.dbValue, this.label);

  /// Exact value stored in the database.
  final String dbValue;

  /// Short label for badges and status rows.
  final String label;

  /// Parses a database value, returning [unknown] for null/unrecognised input.
  static WorkerPaymentStatus fromDb(String? value) {
    if (value == null) return WorkerPaymentStatus.unknown;
    for (final WorkerPaymentStatus status in values) {
      if (status.dbValue == value) return status;
    }
    return WorkerPaymentStatus.unknown;
  }

  /// Whether the payment has been marked as received.
  bool get isReceived => this == WorkerPaymentStatus.received;

  /// Plain-language explanation shown on the payment card.
  String get description => switch (this) {
    WorkerPaymentStatus.pending =>
      'Payment has not been marked as received yet.',
    WorkerPaymentStatus.received =>
      'The worker has marked this payment as received.',
    WorkerPaymentStatus.unknown =>
      'We could not read this payment status. Refresh to try again.',
  };
}
