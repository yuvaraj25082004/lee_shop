import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_payment_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_status.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';

import 'fake_worker_hiring_repository.dart';

ProviderContainer _container(FakeWorkerHiringRepository repo) {
  final ProviderContainer container = ProviderContainer(
    overrides: [workerHiringRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('markReceived suppresses duplicate taps while in flight', () async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      delay: const Duration(milliseconds: 30),
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[
        fakePayment(paymentMethod: WorkerPaymentMethod.upi),
      ],
    );
    final ProviderContainer container = _container(repo);
    final WorkerPaymentController controller = container.read(
      workerPaymentControllerProvider.notifier,
    );

    expect(container.read(workerPaymentControllerProvider).value, isNull);

    final Future<WorkPaymentModel?> first = controller.markReceived(
      bookingId: 'b1',
      confirmationDetails: 'UTR 12345',
    );
    final WorkPaymentModel? second = await controller.markReceived(
      bookingId: 'b1',
      confirmationDetails: 'UTR 99999',
    );
    final WorkPaymentModel? updated = await first;

    expect(second, isNull);
    expect(updated, isNotNull);
    expect(updated!.status, WorkerPaymentStatus.received);
    expect(updated.confirmationDetails, 'UTR 12345');
    expect(repo.markPaymentReceivedCalls, 1);
    expect(repo.lastConfirmationDetails, 'UTR 12345');
    expect(container.read(workerPaymentControllerProvider).value, updated);
  });

  test('markReceived stores a user-safe mapped error', () async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
      paymentUpdateError: const ValidationFailureException(
        'Payment is already marked as received.',
      ),
    );
    final ProviderContainer container = _container(repo);
    final WorkerPaymentController controller = container.read(
      workerPaymentControllerProvider.notifier,
    );

    final WorkPaymentModel? result = await controller.markReceived(
      bookingId: 'b1',
    );

    expect(result, isNull);
    final AsyncValue<WorkPaymentModel?> state = container.read(
      workerPaymentControllerProvider,
    );
    expect(state.hasError, isTrue);
    expect(state.error, isA<ValidationFailureException>());
    expect(
      (state.error! as AppException).userMessage,
      'Payment is already marked as received.',
    );
    expect(repo.markPaymentReceivedCalls, 1);
  });

  test('markReceived refreshes the payment provider after success', () async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
    );
    final ProviderContainer container = _container(repo);

    final WorkPaymentModel? loaded = await container.read(
      workPaymentProvider('b1').future,
    );
    expect(loaded!.status, WorkerPaymentStatus.pending);
    expect(repo.getPaymentCalls, 1);

    final WorkerPaymentController controller = container.read(
      workerPaymentControllerProvider.notifier,
    );
    final WorkPaymentModel? updated = await controller.markReceived(
      bookingId: 'b1',
      confirmationDetails: 'Cash received in full',
    );
    expect(updated!.status, WorkerPaymentStatus.received);

    final WorkPaymentModel? refetched = await container.read(
      workPaymentProvider('b1').future,
    );
    expect(refetched!.status, WorkerPaymentStatus.received);
    expect(refetched.confirmationDetails, 'Cash received in full');
    expect(repo.getPaymentCalls, 2);
  });

  test(
    'markReceived reports a safe error when repository is missing',
    () async {
      final ProviderContainer container = ProviderContainer(
        overrides: [workerHiringRepositoryProvider.overrideWithValue(null)],
      );
      addTearDown(container.dispose);
      final WorkerPaymentController controller = container.read(
        workerPaymentControllerProvider.notifier,
      );

      final WorkPaymentModel? result = await controller.markReceived(
        bookingId: 'b1',
      );

      expect(result, isNull);
      final AsyncValue<WorkPaymentModel?> state = container.read(
        workerPaymentControllerProvider,
      );
      expect(state.hasError, isTrue);
      expect(state.error, isA<UnexpectedException>());
    },
  );
}
