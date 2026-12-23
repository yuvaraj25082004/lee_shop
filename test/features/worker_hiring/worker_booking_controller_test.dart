import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/work_booking_input.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_action.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';

import 'fake_worker_hiring_repository.dart';

WorkBookingInput _input() => WorkBookingInput(
  workerProfileId: 'w1',
  workDescription: 'Fix wiring in the kitchen.',
  workLocation: 'Chennai',
  workDate: DateTime(2026, 12, 25),
  numberOfDays: 2,
  contactNumber: '9876543210',
  paymentMethod: WorkerPaymentMethod.cash,
);

ProviderContainer _container(FakeWorkerHiringRepository repo) {
  final ProviderContainer container = ProviderContainer(
    overrides: [workerHiringRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('createBooking suppresses a duplicate tap while in flight', () async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      delay: const Duration(milliseconds: 30),
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    final ProviderContainer container = _container(repo);
    final WorkerBookingController controller = container.read(
      workerBookingControllerProvider.notifier,
    );

    expect(container.read(workerBookingControllerProvider).value, isNull);

    final Future<WorkBookingModel?> first = controller.createBooking(_input());
    final WorkBookingModel? second = await controller.createBooking(_input());
    final WorkBookingModel? created = await first;

    expect(second, isNull);
    expect(created, isNotNull);
    expect(created!.status, WorkerBookingStatus.pending);
    expect(repo.createBookingCalls, 1);
    expect(container.read(workerBookingControllerProvider).value, created);
  });

  test('createBooking stores a user-safe mapped error', () async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      createBookingError: const ValidationFailureException(
        'This worker is not currently available for booking.',
      ),
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    final ProviderContainer container = _container(repo);
    final WorkerBookingController controller = container.read(
      workerBookingControllerProvider.notifier,
    );

    final WorkBookingModel? result = await controller.createBooking(_input());

    expect(result, isNull);
    final AsyncValue<WorkBookingModel?> state = container.read(
      workerBookingControllerProvider,
    );
    expect(state.hasError, isTrue);
    expect(state.error, isA<ValidationFailureException>());
    expect(
      (state.error! as AppException).userMessage,
      'This worker is not currently available for booking.',
    );
    expect(repo.createBookingCalls, 1);
  });

  test('applyAction updates the booking and refreshes its detail', () async {
    final WorkBookingModel pending = fakeBooking();
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[pending],
    );
    final ProviderContainer container = _container(repo);

    final WorkBookingModel? loaded = await container.read(
      workBookingProvider('b1').future,
    );
    expect(loaded!.status, WorkerBookingStatus.pending);
    expect(repo.getBookingCalls, 1);

    final WorkerBookingController controller = container.read(
      workerBookingControllerProvider.notifier,
    );
    final WorkBookingModel? updated = await controller.applyAction(
      bookingId: 'b1',
      action: WorkerBookingAction.cancel,
    );

    expect(updated, isNotNull);
    expect(updated!.status, WorkerBookingStatus.cancelled);
    expect(repo.updateBookingStatusCalls, 1);
    expect(repo.bookingStatusCalls.single.action, WorkerBookingAction.cancel);
    expect(repo.bookingStatusCalls.single.reason, isNull);

    final WorkBookingModel? refetched = await container.read(
      workBookingProvider('b1').future,
    );
    expect(refetched!.status, WorkerBookingStatus.cancelled);
    expect(repo.getBookingCalls, 2);
  });

  test('missing repository reports a safe unavailable error', () async {
    final ProviderContainer container = ProviderContainer(
      overrides: [workerHiringRepositoryProvider.overrideWithValue(null)],
    );
    addTearDown(container.dispose);
    final WorkerBookingController controller = container.read(
      workerBookingControllerProvider.notifier,
    );

    final WorkBookingModel? result = await controller.createBooking(_input());

    expect(result, isNull);
    final AsyncValue<WorkBookingModel?> state = container.read(
      workerBookingControllerProvider,
    );
    expect(state.hasError, isTrue);
    expect(state.error, isA<UnexpectedException>());
  });
}
