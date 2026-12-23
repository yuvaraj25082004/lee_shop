import 'worker_booking_status.dart';

/// Lifecycle actions a booking participant can request.
///
/// The database trigger and RLS policies remain authoritative: customers may
/// only cancel a pending booking and the assigned worker may accept/reject a
/// pending request, start accepted work and complete in-progress work.
enum WorkerBookingAction {
  accept('ACCEPTED'),
  reject('REJECTED'),
  start('IN_PROGRESS'),
  complete('COMPLETED'),
  cancel('CANCELLED');

  const WorkerBookingAction(this.targetStatusValue);

  /// The `status` value written when this action succeeds.
  final String targetStatusValue;

  /// The status this action moves the booking to.
  WorkerBookingStatus get targetStatus =>
      WorkerBookingStatus.fromDb(targetStatusValue);

  /// Whether the action requires a reason (worker rejection).
  bool get requiresReason => this == WorkerBookingAction.reject;
}
