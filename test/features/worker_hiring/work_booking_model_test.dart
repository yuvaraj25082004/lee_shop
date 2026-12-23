import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/work_booking_input.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_action.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';

import 'fake_worker_hiring_repository.dart';

void main() {
  group('WorkerPaymentMethod', () {
    test('parses database values and falls back to unknown', () {
      expect(WorkerPaymentMethod.fromDb('CASH'), WorkerPaymentMethod.cash);
      expect(WorkerPaymentMethod.fromDb('UPI'), WorkerPaymentMethod.upi);
      expect(WorkerPaymentMethod.fromDb('CARD'), WorkerPaymentMethod.unknown);
      expect(WorkerPaymentMethod.fromDb(null), WorkerPaymentMethod.unknown);
      expect(WorkerPaymentMethod.cash.isSelectable, isTrue);
      expect(WorkerPaymentMethod.upi.isSelectable, isTrue);
      expect(WorkerPaymentMethod.unknown.isSelectable, isFalse);
    });
  });

  group('WorkerBookingStatus', () {
    test('parses all database statuses and keeps unknown safe', () {
      expect(
        WorkerBookingStatus.fromDb('PENDING'),
        WorkerBookingStatus.pending,
      );
      expect(
        WorkerBookingStatus.fromDb('ACCEPTED'),
        WorkerBookingStatus.accepted,
      );
      expect(
        WorkerBookingStatus.fromDb('REJECTED'),
        WorkerBookingStatus.rejected,
      );
      expect(
        WorkerBookingStatus.fromDb('IN_PROGRESS'),
        WorkerBookingStatus.inProgress,
      );
      expect(
        WorkerBookingStatus.fromDb('COMPLETED'),
        WorkerBookingStatus.completed,
      );
      expect(
        WorkerBookingStatus.fromDb('CANCELLED'),
        WorkerBookingStatus.cancelled,
      );
      expect(
        WorkerBookingStatus.fromDb('SOMETHING_NEW'),
        WorkerBookingStatus.unknown,
      );
      expect(WorkerBookingStatus.fromDb(null), WorkerBookingStatus.unknown);
    });

    test('marks finished and unknown statuses as terminal', () {
      expect(WorkerBookingStatus.pending.isTerminal, isFalse);
      expect(WorkerBookingStatus.accepted.isTerminal, isFalse);
      expect(WorkerBookingStatus.inProgress.isTerminal, isFalse);
      expect(WorkerBookingStatus.rejected.isTerminal, isTrue);
      expect(WorkerBookingStatus.completed.isTerminal, isTrue);
      expect(WorkerBookingStatus.cancelled.isTerminal, isTrue);
      expect(WorkerBookingStatus.unknown.isTerminal, isTrue);
    });
  });

  group('WorkerBookingAction', () {
    test('maps actions to target statuses', () {
      expect(
        WorkerBookingAction.accept.targetStatus,
        WorkerBookingStatus.accepted,
      );
      expect(
        WorkerBookingAction.reject.targetStatus,
        WorkerBookingStatus.rejected,
      );
      expect(
        WorkerBookingAction.start.targetStatus,
        WorkerBookingStatus.inProgress,
      );
      expect(
        WorkerBookingAction.complete.targetStatus,
        WorkerBookingStatus.completed,
      );
      expect(
        WorkerBookingAction.cancel.targetStatus,
        WorkerBookingStatus.cancelled,
      );
      expect(WorkerBookingAction.reject.requiresReason, isTrue);
      expect(WorkerBookingAction.accept.requiresReason, isFalse);
    });
  });

  group('WorkBookingInput', () {
    test('serializes only client-writable columns', () {
      final WorkBookingInput input = WorkBookingInput(
        workerProfileId: 'w1',
        workDescription: 'Fix wiring in the kitchen.',
        workLocation: 'Chennai',
        workDate: DateTime(2026, 12, 25, 14, 30),
        numberOfDays: 3,
        contactNumber: '9876543210',
        additionalInstructions: 'Call before arriving.',
        paymentMethod: WorkerPaymentMethod.upi,
      );

      final Map<String, dynamic> row = input.toRow();
      expect(row, <String, dynamic>{
        'worker_profile_id': 'w1',
        'work_description': 'Fix wiring in the kitchen.',
        'work_location': 'Chennai',
        'work_date': '2026-12-25',
        'number_of_days': 3,
        'contact_number': '9876543210',
        'additional_instructions': 'Call before arriving.',
        'payment_method': 'UPI',
      });
      expect(
        row.keys,
        isNot(contains(anyOf('status', 'customer_id', 'worker_user_id'))),
      );
      expect(row.keys, isNot(contains('daily_salary_paise')));
      expect(row.keys, isNot(contains('estimated_total_paise')));
    });
  });

  group('WorkBookingModel.fromJson', () {
    test('parses a booking row with server-owned snapshots', () {
      final WorkBookingModel booking = WorkBookingModel.fromJson(
        <String, dynamic>{
          'id': 'b1',
          'customer_id': 'u1',
          'customer_name': 'Test Customer',
          'worker_profile_id': 'w1',
          'worker_user_id': 'worker_user_w1',
          'worker_name': 'Ravi Kumar',
          'worker_primary_skill': 'Electrician',
          'work_description': 'Fix wiring in the kitchen and hall.',
          'work_location': 'Chennai',
          'work_date': '2026-12-25',
          'number_of_days': 3,
          'contact_number': '9876543210',
          'additional_instructions': 'Bring ladder.',
          'payment_method': 'UPI',
          'daily_salary_paise': 80000,
          'estimated_total_paise': 240000,
          'status': 'PENDING',
          'status_reason': null,
          'created_at': '2026-01-01T09:00:00Z',
          'updated_at': '2026-01-02T10:00:00Z',
        },
      );

      expect(booking.id, 'b1');
      expect(booking.customerId, 'u1');
      expect(booking.customerName, 'Test Customer');
      expect(booking.workerProfileId, 'w1');
      expect(booking.workerUserId, 'worker_user_w1');
      expect(booking.workerName, 'Ravi Kumar');
      expect(booking.workerPrimarySkill, 'Electrician');
      expect(booking.workDescription, 'Fix wiring in the kitchen and hall.');
      expect(booking.workLocation, 'Chennai');
      expect(booking.workDate, DateTime(2026, 12, 25));
      expect(booking.numberOfDays, 3);
      expect(booking.contactNumber, '9876543210');
      expect(booking.additionalInstructions, 'Bring ladder.');
      expect(booking.paymentMethod, WorkerPaymentMethod.upi);
      expect(booking.dailySalaryPaise, 80000);
      expect(booking.estimatedTotalPaise, 240000);
      expect(booking.status, WorkerBookingStatus.pending);
      expect(booking.statusReason, isNull);
      expect(booking.createdAt, DateTime.utc(2026, 1, 1, 9));
      expect(booking.updatedAt, DateTime.utc(2026, 1, 2, 10));
    });

    test('tolerates missing optional fields and unknown values', () {
      final WorkBookingModel booking = WorkBookingModel.fromJson(
        <String, dynamic>{
          'id': 'b2',
          'payment_method': 'CARD',
          'status': 'SOMETHING_NEW',
          'created_at': 'not-a-date',
        },
      );

      expect(booking.id, 'b2');
      expect(booking.customerId, '');
      expect(booking.customerName, '');
      expect(booking.workerProfileId, '');
      expect(booking.workerUserId, '');
      expect(booking.workerName, '');
      expect(booking.workerPrimarySkill, '');
      expect(booking.workDescription, '');
      expect(booking.workLocation, '');
      expect(booking.numberOfDays, 0);
      expect(booking.contactNumber, '');
      expect(booking.additionalInstructions, isNull);
      expect(booking.paymentMethod, WorkerPaymentMethod.unknown);
      expect(booking.dailySalaryPaise, 0);
      expect(booking.estimatedTotalPaise, 0);
      expect(booking.status, WorkerBookingStatus.unknown);
      expect(booking.statusReason, isNull);
    });

    test('exposes participant roles and legal lifecycle actions', () {
      final WorkBookingModel pending = fakeBooking();
      expect(pending.isCustomer('u1'), isTrue);
      expect(pending.isWorker('u1'), isFalse);
      expect(pending.isWorker('worker_user_w1'), isTrue);
      expect(pending.isCustomer('worker_user_w1'), isFalse);
      expect(pending.isParticipant('u1'), isTrue);
      expect(pending.isParticipant('worker_user_w1'), isTrue);
      expect(pending.isParticipant('someone_else'), isFalse);
      expect(pending.isParticipant(null), isFalse);

      expect(pending.canCustomerCancel('u1'), isTrue);
      expect(pending.canCustomerCancel('worker_user_w1'), isFalse);
      expect(pending.canWorkerAccept('worker_user_w1'), isTrue);
      expect(pending.canWorkerReject('worker_user_w1'), isTrue);
      expect(pending.canWorkerAccept('u1'), isFalse);
      expect(pending.canWorkerStart('worker_user_w1'), isFalse);
      expect(pending.canWorkerComplete('worker_user_w1'), isFalse);

      final WorkBookingModel accepted = pending.copyWith(
        status: WorkerBookingStatus.accepted,
      );
      expect(accepted.canCustomerCancel('u1'), isFalse);
      expect(accepted.canWorkerAccept('worker_user_w1'), isFalse);
      expect(accepted.canWorkerReject('worker_user_w1'), isFalse);
      expect(accepted.canWorkerStart('worker_user_w1'), isTrue);
      expect(accepted.canWorkerComplete('worker_user_w1'), isFalse);

      final WorkBookingModel inProgress = accepted.copyWith(
        status: WorkerBookingStatus.inProgress,
      );
      expect(inProgress.canWorkerStart('worker_user_w1'), isFalse);
      expect(inProgress.canWorkerComplete('worker_user_w1'), isTrue);

      final WorkBookingModel completed = inProgress.copyWith(
        status: WorkerBookingStatus.completed,
      );
      expect(completed.canWorkerComplete('worker_user_w1'), isFalse);
      expect(completed.status.isTerminal, isTrue);
    });

    test('copyWith preserves or clears the status reason explicitly', () {
      final WorkBookingModel rejected = fakeBooking(
        status: WorkerBookingStatus.rejected,
        statusReason: 'Already booked.',
      );
      final WorkBookingModel preserved = rejected.copyWith(
        status: WorkerBookingStatus.rejected,
      );
      expect(preserved.statusReason, 'Already booked.');

      final WorkBookingModel cleared = rejected.copyWith(
        status: WorkerBookingStatus.pending,
        statusReason: null,
      );
      expect(cleared.statusReason, isNull);
    });
  });
}
