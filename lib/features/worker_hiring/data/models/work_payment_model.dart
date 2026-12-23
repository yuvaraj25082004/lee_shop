import '../../domain/worker_payment_method.dart';
import '../../domain/worker_payment_status.dart';

/// A payment row from `public.work_payments`.
///
/// One row is created automatically for each booking by the database trigger.
/// Payment facts (amount, method, participants and receipt metadata) are
/// server-owned; parsing is defensive and unknown values never throw.
class WorkPaymentModel {
  const WorkPaymentModel({
    required this.id,
    required this.bookingId,
    required this.customerId,
    required this.workerUserId,
    required this.amountPaise,
    required this.paymentMethod,
    required this.status,
    this.receivedAt,
    this.receivedBy,
    this.confirmationDetails,
    required this.createdAt,
    required this.updatedAt,
  });

  static const Object _unset = Object();

  final String id;
  final String bookingId;
  final String customerId;
  final String workerUserId;

  /// Integer paise; fixed from the booking's estimated total.
  final int amountPaise;
  final WorkerPaymentMethod paymentMethod;
  final WorkerPaymentStatus status;

  /// UTC timestamp when the worker marked the payment received.
  final DateTime? receivedAt;
  final String? receivedBy;

  /// Optional worker note/UPI reference (max 500 characters in the database).
  final String? confirmationDetails;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool isCustomer(String? userId) => userId != null && userId == customerId;

  bool isWorker(String? userId) => userId != null && userId == workerUserId;

  bool isParticipant(String? userId) => isCustomer(userId) || isWorker(userId);

  /// Only the assigned worker can mark a pending payment as received.
  bool canWorkerMarkReceived(String? userId) =>
      isWorker(userId) && status == WorkerPaymentStatus.pending;

  factory WorkPaymentModel.fromJson(Map<String, dynamic> json) {
    return WorkPaymentModel(
      id: json['id'] as String? ?? '',
      bookingId: json['booking_id'] as String? ?? '',
      customerId: json['customer_id'] as String? ?? '',
      workerUserId: json['worker_user_id'] as String? ?? '',
      amountPaise: (json['amount_paise'] as num?)?.toInt() ?? 0,
      paymentMethod: WorkerPaymentMethod.fromDb(
        json['payment_method'] as String?,
      ),
      status: WorkerPaymentStatus.fromDb(json['status'] as String?),
      receivedAt: _parseTimestamp(json['received_at']),
      receivedBy: json['received_by'] as String?,
      confirmationDetails: json['confirmation_details'] as String?,
      createdAt: _parseTimestamp(json['created_at']) ?? _nowUtc(),
      updatedAt: _parseTimestamp(json['updated_at']) ?? _nowUtc(),
    );
  }

  WorkPaymentModel copyWith({
    WorkerPaymentStatus? status,
    Object? receivedAt = _unset,
    Object? receivedBy = _unset,
    Object? confirmationDetails = _unset,
    DateTime? updatedAt,
  }) {
    return WorkPaymentModel(
      id: id,
      bookingId: bookingId,
      customerId: customerId,
      workerUserId: workerUserId,
      amountPaise: amountPaise,
      paymentMethod: paymentMethod,
      status: status ?? this.status,
      receivedAt: identical(receivedAt, _unset)
          ? this.receivedAt
          : receivedAt as DateTime?,
      receivedBy: identical(receivedBy, _unset)
          ? this.receivedBy
          : receivedBy as String?,
      confirmationDetails: identical(confirmationDetails, _unset)
          ? this.confirmationDetails
          : confirmationDetails as String?,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseTimestamp(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }

  static DateTime _nowUtc() => DateTime.now().toUtc();
}
