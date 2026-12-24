/// Payment method chosen when a customer hires a worker.
///
/// Mirrors the `payment_method` CHECK constraint on `public.work_bookings`.
/// Actual payment tracking is handled separately by `public.work_payments`.
enum WorkerPaymentMethod {
  cash('CASH', 'Cash'),
  upi('UPI', 'UPI'),
  unknown('UNKNOWN', 'Unknown');

  const WorkerPaymentMethod(this.dbValue, this.label);

  /// Exact value stored in the database.
  final String dbValue;

  /// Short label shown in booking summaries.
  final String label;

  /// Parses a database value, returning [unknown] for null/unrecognised input.
  static WorkerPaymentMethod fromDb(String? value) {
    if (value == null) return WorkerPaymentMethod.unknown;
    for (final WorkerPaymentMethod method in values) {
      if (method.dbValue == value) return method;
    }
    return WorkerPaymentMethod.unknown;
  }

  /// Whether this method can be selected on a new hire request.
  bool get isSelectable =>
      this == WorkerPaymentMethod.cash || this == WorkerPaymentMethod.upi;

  /// Plain-language explanation shown beside the payment selector.
  String get description => switch (this) {
    WorkerPaymentMethod.cash =>
      'Pay the worker in cash after the work. The worker marks it as '
          'received in the app.',
    WorkerPaymentMethod.upi =>
      'Pay the worker by UPI after the work. Keep the transaction reference '
          'for your records; the worker marks it as received in the app.',
    WorkerPaymentMethod.unknown => 'Payment method not recognised.',
  };
}
