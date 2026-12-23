import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_payment_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_status.dart';

import 'fake_worker_hiring_repository.dart';

void main() {
  group('WorkerPaymentStatus', () {
    test('parses database values and keeps unknown safe', () {
      expect(
        WorkerPaymentStatus.fromDb('PENDING'),
        WorkerPaymentStatus.pending,
      );
      expect(
        WorkerPaymentStatus.fromDb('RECEIVED'),
        WorkerPaymentStatus.received,
      );
      expect(
        WorkerPaymentStatus.fromDb('REFUNDED'),
        WorkerPaymentStatus.unknown,
      );
      expect(WorkerPaymentStatus.fromDb(null), WorkerPaymentStatus.unknown);
      expect(WorkerPaymentStatus.pending.label, 'Payment pending');
      expect(WorkerPaymentStatus.received.label, 'Payment received');
      expect(WorkerPaymentStatus.received.isReceived, isTrue);
      expect(WorkerPaymentStatus.pending.isReceived, isFalse);
      expect(
        WorkerPaymentStatus.unknown.description,
        contains('could not read'),
      );
    });
  });

  group('WorkPaymentModel.fromJson', () {
    test('parses a payment row with receipt details', () {
      final WorkPaymentModel payment = WorkPaymentModel.fromJson(
        <String, dynamic>{
          'id': 'p1',
          'booking_id': 'b1',
          'customer_id': 'u1',
          'worker_user_id': 'worker_user_w1',
          'amount_paise': 160000,
          'payment_method': 'UPI',
          'status': 'RECEIVED',
          'received_at': '2026-01-04T10:30:00Z',
          'received_by': 'worker_user_w1',
          'confirmation_details': 'UTR 12345',
          'created_at': '2026-01-01T09:00:00Z',
          'updated_at': '2026-01-04T10:30:00Z',
        },
      );

      expect(payment.id, 'p1');
      expect(payment.bookingId, 'b1');
      expect(payment.customerId, 'u1');
      expect(payment.workerUserId, 'worker_user_w1');
      expect(payment.amountPaise, 160000);
      expect(payment.paymentMethod, WorkerPaymentMethod.upi);
      expect(payment.status, WorkerPaymentStatus.received);
      expect(payment.receivedAt, DateTime.utc(2026, 1, 4, 10, 30));
      expect(payment.receivedBy, 'worker_user_w1');
      expect(payment.confirmationDetails, 'UTR 12345');
      expect(payment.createdAt, DateTime.utc(2026, 1, 1, 9));
      expect(payment.updatedAt, DateTime.utc(2026, 1, 4, 10, 30));
    });

    test('tolerates missing fields and unrecognised values', () {
      final WorkPaymentModel payment = WorkPaymentModel.fromJson(
        <String, dynamic>{
          'id': 'p2',
          'payment_method': 'CARD',
          'status': 'SOMETHING_NEW',
          'received_at': 'not-a-date',
          'created_at': 'not-a-date',
        },
      );

      expect(payment.id, 'p2');
      expect(payment.bookingId, '');
      expect(payment.amountPaise, 0);
      expect(payment.paymentMethod, WorkerPaymentMethod.unknown);
      expect(payment.status, WorkerPaymentStatus.unknown);
      expect(payment.receivedAt, isNull);
      expect(payment.confirmationDetails, isNull);
    });

    test('exposes participant roles and worker receipt capability', () {
      final WorkPaymentModel pending = fakePayment();
      expect(pending.isCustomer('u1'), isTrue);
      expect(pending.isWorker('u1'), isFalse);
      expect(pending.isWorker('worker_user_w1'), isTrue);
      expect(pending.isCustomer('worker_user_w1'), isFalse);
      expect(pending.isParticipant('u1'), isTrue);
      expect(pending.isParticipant('worker_user_w1'), isTrue);
      expect(pending.isParticipant('someone_else'), isFalse);
      expect(pending.isParticipant(null), isFalse);
      expect(pending.canWorkerMarkReceived('worker_user_w1'), isTrue);
      expect(pending.canWorkerMarkReceived('u1'), isFalse);
      expect(pending.canWorkerMarkReceived(null), isFalse);

      final WorkPaymentModel received = pending.copyWith(
        status: WorkerPaymentStatus.received,
        receivedAt: DateTime.utc(2026, 1, 4, 10, 30),
        receivedBy: 'worker_user_w1',
        confirmationDetails: 'Cash received in full',
      );
      expect(received.canWorkerMarkReceived('worker_user_w1'), isFalse);

      final WorkPaymentModel unknown = pending.copyWith(
        status: WorkerPaymentStatus.unknown,
      );
      expect(unknown.canWorkerMarkReceived('worker_user_w1'), isFalse);
    });

    test('copyWith preserves or clears receipt fields explicitly', () {
      final WorkPaymentModel received = fakePayment(
        status: WorkerPaymentStatus.received,
        receivedAt: DateTime.utc(2026, 1, 4, 10, 30),
        receivedBy: 'worker_user_w1',
        confirmationDetails: 'UTR 12345',
      );
      final WorkPaymentModel preserved = received.copyWith(
        status: WorkerPaymentStatus.received,
      );
      expect(preserved.receivedAt, DateTime.utc(2026, 1, 4, 10, 30));
      expect(preserved.receivedBy, 'worker_user_w1');
      expect(preserved.confirmationDetails, 'UTR 12345');

      final WorkPaymentModel cleared = received.copyWith(
        status: WorkerPaymentStatus.pending,
        receivedAt: null,
        receivedBy: null,
        confirmationDetails: null,
      );
      expect(cleared.receivedAt, isNull);
      expect(cleared.receivedBy, isNull);
      expect(cleared.confirmationDetails, isNull);
    });
  });
}
