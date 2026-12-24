import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lee_shop/app/theme/app_spacing.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/core/format/money.dart';
import 'package:lee_shop/core/widgets/price_text.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_payment_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_status.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/widgets/booking_payment_card.dart';

import 'fake_worker_hiring_repository.dart';

Future<void> _pumpCard(
  WidgetTester tester,
  FakeWorkerHiringRepository repo, {
  String? currentUserId = 'u1',
  Size size = const Size(1400, 6000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final ProviderContainer container = ProviderContainer(
    overrides: [workerHiringRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          appBar: AppBar(title: const Text('Booking Details')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              BookingPaymentCard(bookingId: 'b1', currentUserId: currentUserId),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('customer sees pending UPI payment with no receipt action', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      bookings: <WorkBookingModel>[
        fakeBooking(paymentMethod: WorkerPaymentMethod.upi),
      ],
      payments: <WorkPaymentModel>[
        fakePayment(paymentMethod: WorkerPaymentMethod.upi),
      ],
    );
    await _pumpCard(tester, repo, currentUserId: 'u1');

    expect(find.byKey(const Key('booking_payment_card')), findsOneWidget);
    expect(find.text('Payment pending'), findsOneWidget);
    expect(
      find.text(
        'Pay the worker by UPI. The worker will mark it as received once paid.',
      ),
      findsOneWidget,
    );
    expect(find.text('UPI payment'), findsOneWidget);
    expect(
      tester.widget<PriceText>(find.byKey(const Key('payment_amount'))).paise,
      160000,
    );
    expect(find.byKey(const Key('payment_mark_received')), findsNothing);
    expect(repo.getPaymentCalls, 1);
    expect(repo.lastPaymentBookingId, 'b1');
    expect(repo.markPaymentReceivedCalls, 0);
  });

  testWidgets('worker marks UPI payment received with an optional reference', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[
        fakeBooking(paymentMethod: WorkerPaymentMethod.upi),
      ],
      payments: <WorkPaymentModel>[
        fakePayment(paymentMethod: WorkerPaymentMethod.upi),
      ],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    expect(
      find.text(
        'Confirm once you have received the full amount. This cannot be '
        'undone from the app.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('payment_mark_received')));
    await tester.pumpAndSettle();

    expect(find.text('Mark payment received?'), findsOneWidget);
    final String summary = tester
        .widget<Text>(find.byKey(const Key('payment_confirm_summary')))
        .data!;
    expect(summary, contains(Money.formatPaise(160000)));
    expect(summary, contains('UPI'));
    expect(find.text('UPI reference (optional)'), findsOneWidget);
    expect(find.text('e.g. UTR or transaction ID'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('payment_details_input')),
      'UTR 12345',
    );
    await tester.tap(find.byKey(const Key('payment_confirm_received')));
    await tester.pumpAndSettle();

    expect(repo.markPaymentReceivedCalls, 1);
    expect(repo.lastPaymentBookingId, 'b1');
    expect(repo.lastConfirmationDetails, 'UTR 12345');
    expect(repo.payments.single.status, WorkerPaymentStatus.received);
    expect(repo.payments.single.confirmationDetails, 'UTR 12345');
    expect(repo.payments.single.receivedBy, 'worker_user_w1');
    expect(find.text('Payment received'), findsOneWidget);
    expect(
      find.text('The worker has marked this payment as received.'),
      findsOneWidget,
    );
    expect(find.text('UPI reference'), findsOneWidget);
    expect(find.text('UTR 12345'), findsOneWidget);
    expect(find.byKey(const Key('payment_received_at')), findsOneWidget);
    expect(find.byKey(const Key('payment_mark_received')), findsNothing);
    expect(find.text('Payment marked as received.'), findsOneWidget);
  });

  testWidgets('worker can cancel the received confirmation dialog', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    await tester.tap(find.byKey(const Key('payment_mark_received')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment_confirm_cancel')));
    await tester.pumpAndSettle();

    expect(repo.markPaymentReceivedCalls, 0);
    expect(find.text('Payment pending'), findsOneWidget);
    expect(find.byKey(const Key('payment_mark_received')), findsOneWidget);
  });

  testWidgets('payment note longer than 500 characters is rejected locally', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    await tester.tap(find.byKey(const Key('payment_mark_received')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('payment_details_input')),
      List<String>.filled(501, 'a').join(),
    );
    await tester.tap(find.byKey(const Key('payment_confirm_received')));
    await tester.pump();

    expect(
      find.text('Use 500 characters or fewer for the payment note.'),
      findsOneWidget,
    );
    expect(repo.markPaymentReceivedCalls, 0);
    expect(find.text('Mark payment received?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('payment_confirm_cancel')));
    await tester.pumpAndSettle();
  });

  testWidgets('worker marks cash payment received without a note', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    await tester.tap(find.byKey(const Key('payment_mark_received')));
    await tester.pumpAndSettle();

    expect(find.text('Payment note (optional)'), findsOneWidget);
    expect(find.text('e.g. Cash received in full'), findsOneWidget);
    await tester.tap(find.byKey(const Key('payment_confirm_received')));
    await tester.pumpAndSettle();

    expect(repo.markPaymentReceivedCalls, 1);
    expect(repo.lastConfirmationDetails, isNull);
    expect(repo.payments.single.status, WorkerPaymentStatus.received);
    expect(repo.payments.single.confirmationDetails, isNull);
    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('Cash payment'), findsOneWidget);
    expect(find.byKey(const Key('payment_confirmation_details')), findsNothing);
  });

  testWidgets('received payment shows receipt facts without an action', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[
        fakePayment(
          status: WorkerPaymentStatus.received,
          receivedAt: DateTime.utc(2026, 1, 4, 10, 30),
          receivedBy: 'worker_user_w1',
          confirmationDetails: 'Cash received in full',
        ),
      ],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('Cash payment'), findsOneWidget);
    expect(find.text('Cash received in full'), findsOneWidget);
    expect(find.text('Payment note'), findsOneWidget);
    expect(find.byKey(const Key('payment_received_at')), findsOneWidget);
    expect(find.byKey(const Key('payment_mark_received')), findsNothing);
  });

  testWidgets('unknown payment status is never actionable', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[
        fakePayment(status: WorkerPaymentStatus.unknown),
      ],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    expect(find.text('Payment unknown'), findsOneWidget);
    expect(
      find.text('We could not read this payment status. Refresh to try again.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('payment_mark_received')), findsNothing);
  });

  testWidgets('payment load failure shows an inline retryable error', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
      paymentError: const ValidationFailureException(
        'Payment could not be loaded right now.',
      ),
    );
    await _pumpCard(tester, repo, currentUserId: 'u1');

    expect(find.byKey(const Key('payment_load_error')), findsOneWidget);
    expect(find.text('Could not load payment details'), findsOneWidget);
    expect(find.text('Payment could not be loaded right now.'), findsOneWidget);
    expect(find.byKey(const Key('payment_status')), findsNothing);

    final int callsBeforeRetry = repo.getPaymentCalls;
    repo.paymentError = null;
    await tester.tap(find.byKey(const Key('payment_retry')));
    await tester.pumpAndSettle();

    expect(find.text('Payment pending'), findsOneWidget);
    expect(repo.getPaymentCalls, greaterThan(callsBeforeRetry));
  });

  testWidgets('missing payment record can be retried', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      autoCreatePayments: false,
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpCard(tester, repo, currentUserId: 'u1');

    expect(find.byKey(const Key('payment_missing')), findsOneWidget);
    expect(find.text('Payment details unavailable'), findsOneWidget);
    expect(find.byKey(const Key('payment_mark_received')), findsNothing);

    repo.payments.add(fakePayment());
    await tester.tap(find.byKey(const Key('payment_retry')));
    await tester.pumpAndSettle();

    expect(find.text('Payment pending'), findsOneWidget);
    expect(repo.getPaymentCalls, 2);
  });

  testWidgets('failed receipt update keeps payment pending and shows error', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
      paymentUpdateError: const ValidationFailureException(
        'Payment can only move from PENDING to RECEIVED.',
      ),
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    await tester.tap(find.byKey(const Key('payment_mark_received')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment_confirm_received')));
    await tester.pumpAndSettle();

    expect(repo.markPaymentReceivedCalls, 1);
    expect(repo.payments.single.status, WorkerPaymentStatus.pending);
    final Finder error = find.byKey(const Key('payment_action_error'));
    expect(error, findsOneWidget);
    expect(
      tester.widget<Text>(error).data,
      'Payment can only move from PENDING to RECEIVED.',
    );
    expect(find.text('Payment pending'), findsOneWidget);
    expect(find.byKey(const Key('payment_mark_received')), findsOneWidget);
  });

  testWidgets('payment card fits a narrow phone width without overflow', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[
        fakePayment(
          paymentMethod: WorkerPaymentMethod.upi,
          status: WorkerPaymentStatus.received,
          receivedAt: DateTime.utc(2026, 1, 4, 10, 30),
          receivedBy: 'worker_user_w1',
          confirmationDetails:
              'Paid via UPI ref 123456789012 with a long descriptive note '
              'that should wrap cleanly inside the card.',
        ),
      ],
    );
    await _pumpCard(
      tester,
      repo,
      currentUserId: 'worker_user_w1',
      size: const Size(360, 800),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('booking_payment_card')), findsOneWidget);
    expect(find.text('Payment received'), findsOneWidget);
    expect(find.text('UPI payment'), findsOneWidget);
  });

  testWidgets('customer pending payment shows method guidance and refresh', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      bookings: <WorkBookingModel>[
        fakeBooking(paymentMethod: WorkerPaymentMethod.upi),
      ],
      payments: <WorkPaymentModel>[
        fakePayment(paymentMethod: WorkerPaymentMethod.upi),
      ],
    );
    await _pumpCard(tester, repo, currentUserId: 'u1');

    expect(find.byKey(const Key('payment_help_note')), findsOneWidget);
    expect(
      find.text(
        'Send the payment to the worker by UPI. Keep your transaction '
        'reference until they record receipt.',
      ),
      findsOneWidget,
    );

    final int callsBeforeRefresh = repo.getPaymentCalls;
    await tester.tap(find.byKey(const Key('payment_refresh_button')));
    await tester.pumpAndSettle();
    expect(repo.getPaymentCalls, greaterThan(callsBeforeRefresh));
    expect(find.text('Payment pending'), findsOneWidget);
  });

  testWidgets('worker pending payment shows receipt guidance', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
      payments: <WorkPaymentModel>[fakePayment()],
    );
    await _pumpCard(tester, repo, currentUserId: 'worker_user_w1');

    expect(
      find.text(
        'Only mark this as received after confirming the full amount. '
        'Receipt facts cannot be changed later.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('customer pending payment fits a narrow phone width', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      bookings: <WorkBookingModel>[
        fakeBooking(paymentMethod: WorkerPaymentMethod.upi),
      ],
      payments: <WorkPaymentModel>[
        fakePayment(paymentMethod: WorkerPaymentMethod.upi),
      ],
    );
    await _pumpCard(
      tester,
      repo,
      currentUserId: 'u1',
      size: const Size(360, 800),
    );

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('payment_help_note')), findsOneWidget);
    expect(find.byKey(const Key('booking_payment_card')), findsOneWidget);
  });
}
