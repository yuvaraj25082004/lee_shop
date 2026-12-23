import '../../domain/worker_booking_status.dart';
import '../../domain/worker_payment_method.dart';

/// A booking row from `public.work_bookings`.
///
/// Parsing is defensive: missing optional fields never throw and an
/// unrecognised status becomes [WorkerBookingStatus.unknown].
class WorkBookingModel {
  const WorkBookingModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.workerProfileId,
    required this.workerUserId,
    required this.workerName,
    required this.workerPrimarySkill,
    required this.workDescription,
    required this.workLocation,
    required this.workDate,
    required this.numberOfDays,
    required this.contactNumber,
    this.additionalInstructions,
    required this.paymentMethod,
    required this.dailySalaryPaise,
    required this.estimatedTotalPaise,
    required this.status,
    this.statusReason,
    required this.createdAt,
    required this.updatedAt,
  });

  static const Object _unset = Object();

  final String id;
  final String customerId;
  final String customerName;
  final String workerProfileId;
  final String workerUserId;
  final String workerName;
  final String workerPrimarySkill;
  final String workDescription;
  final String workLocation;

  /// Date-only work date (local midnight).
  final DateTime workDate;
  final int numberOfDays;
  final String contactNumber;
  final String? additionalInstructions;
  final WorkerPaymentMethod paymentMethod;

  /// Integer paise; snapshot of the worker's daily rate at hire time.
  final int dailySalaryPaise;

  /// Integer paise; `dailySalaryPaise * numberOfDays`, fixed at hire time.
  final int estimatedTotalPaise;
  final WorkerBookingStatus status;
  final String? statusReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool isCustomer(String? userId) => userId != null && userId == customerId;

  bool isWorker(String? userId) => userId != null && userId == workerUserId;

  bool isParticipant(String? userId) => isCustomer(userId) || isWorker(userId);

  /// A customer may cancel only while the request is still pending.
  bool canCustomerCancel(String? userId) =>
      isCustomer(userId) && status == WorkerBookingStatus.pending;

  /// The assigned worker may accept a pending request.
  bool canWorkerAccept(String? userId) =>
      isWorker(userId) && status == WorkerBookingStatus.pending;

  /// The assigned worker may reject a pending request with a reason.
  bool canWorkerReject(String? userId) =>
      isWorker(userId) && status == WorkerBookingStatus.pending;

  /// The assigned worker may start accepted work.
  bool canWorkerStart(String? userId) =>
      isWorker(userId) && status == WorkerBookingStatus.accepted;

  /// The assigned worker may complete work that is in progress.
  bool canWorkerComplete(String? userId) =>
      isWorker(userId) && status == WorkerBookingStatus.inProgress;

  factory WorkBookingModel.fromJson(Map<String, dynamic> json) {
    return WorkBookingModel(
      id: json['id'] as String? ?? '',
      customerId: json['customer_id'] as String? ?? '',
      customerName: json['customer_name'] as String? ?? '',
      workerProfileId: json['worker_profile_id'] as String? ?? '',
      workerUserId: json['worker_user_id'] as String? ?? '',
      workerName: json['worker_name'] as String? ?? '',
      workerPrimarySkill: json['worker_primary_skill'] as String? ?? '',
      workDescription: json['work_description'] as String? ?? '',
      workLocation: json['work_location'] as String? ?? '',
      workDate: _parseDateOnly(json['work_date']) ?? _todayUtc(),
      numberOfDays: (json['number_of_days'] as num?)?.toInt() ?? 0,
      contactNumber: json['contact_number'] as String? ?? '',
      additionalInstructions: json['additional_instructions'] as String?,
      paymentMethod: WorkerPaymentMethod.fromDb(
        json['payment_method'] as String?,
      ),
      dailySalaryPaise: (json['daily_salary_paise'] as num?)?.toInt() ?? 0,
      estimatedTotalPaise:
          (json['estimated_total_paise'] as num?)?.toInt() ?? 0,
      status: WorkerBookingStatus.fromDb(json['status'] as String?),
      statusReason: json['status_reason'] as String?,
      createdAt: _parseTimestamp(json['created_at']) ?? _nowUtc(),
      updatedAt: _parseTimestamp(json['updated_at']) ?? _nowUtc(),
    );
  }

  WorkBookingModel copyWith({
    WorkerBookingStatus? status,
    Object? statusReason = _unset,
    DateTime? updatedAt,
  }) {
    return WorkBookingModel(
      id: id,
      customerId: customerId,
      customerName: customerName,
      workerProfileId: workerProfileId,
      workerUserId: workerUserId,
      workerName: workerName,
      workerPrimarySkill: workerPrimarySkill,
      workDescription: workDescription,
      workLocation: workLocation,
      workDate: workDate,
      numberOfDays: numberOfDays,
      contactNumber: contactNumber,
      additionalInstructions: additionalInstructions,
      paymentMethod: paymentMethod,
      dailySalaryPaise: dailySalaryPaise,
      estimatedTotalPaise: estimatedTotalPaise,
      status: status ?? this.status,
      statusReason: identical(statusReason, _unset)
          ? this.statusReason
          : statusReason as String?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  static DateTime? _parseDateOnly(Object? value) {
    if (value is! String || value.isEmpty) return null;
    final DateTime? parsed = DateTime.tryParse(value);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static DateTime _todayUtc() {
    final DateTime now = DateTime.now().toUtc();
    return DateTime(now.year, now.month, now.day);
  }

  static DateTime _nowUtc() => DateTime.now().toUtc();
}
