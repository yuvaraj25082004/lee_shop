import 'worker_payment_method.dart';

/// Validated customer input for a new hire request.
///
/// Only the fields a customer types are sent. Customer identity, worker name
/// and skill snapshots, daily salary, estimated total, status and timestamps
/// are all assigned by the `work_hire_bookings_*` database triggers, so they
/// are deliberately excluded from [toRow].
class WorkBookingInput {
  const WorkBookingInput({
    required this.workerProfileId,
    required this.workDescription,
    required this.workLocation,
    required this.workDate,
    required this.numberOfDays,
    required this.contactNumber,
    this.additionalInstructions,
    required this.paymentMethod,
  });

  /// `public.worker_profiles.id` of the chosen worker.
  final String workerProfileId;
  final String workDescription;
  final String workLocation;

  /// Calendar date of the work (local date, no time component is sent).
  final DateTime workDate;
  final int numberOfDays;

  /// 10-digit Indian mobile number (digits only, starting with 6-9).
  final String contactNumber;
  final String? additionalInstructions;
  final WorkerPaymentMethod paymentMethod;

  /// Column map for `public.work_bookings` insert.
  Map<String, dynamic> toRow() => <String, dynamic>{
    'worker_profile_id': workerProfileId,
    'work_description': workDescription,
    'work_location': workLocation,
    'work_date': formatDate(workDate),
    'number_of_days': numberOfDays,
    'contact_number': contactNumber,
    'additional_instructions': additionalInstructions,
    'payment_method': paymentMethod.dbValue,
  };

  /// Formats [date] as the SQL `date` literal `YYYY-MM-DD`.
  static String formatDate(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
