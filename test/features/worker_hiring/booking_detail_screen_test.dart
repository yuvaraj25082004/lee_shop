import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lee_shop/app/router/app_routes.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/core/format/money.dart';
import 'package:lee_shop/core/widgets/price_text.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_action.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/booking_detail_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/find_workers_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<void> _pumpDetail(
  WidgetTester tester,
  FakeWorkerHiringRepository repo, {
  String bookingId = 'b1',
}) async {
  tester.view.physicalSize = const Size(1400, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final ProviderContainer container = ProviderContainer(
    overrides: [workerHiringRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.workHireBookingDetailPath(bookingId),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workHireFindWorkers,
        builder: (_, _) => const FindWorkersScreen(),
      ),
      GoRoute(
        path: AppRoutes.workHireBookingDetail,
        builder: (_, GoRouterState state) =>
            BookingDetailScreen(bookingId: state.pathParameters['id'] ?? ''),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('customer sees booking facts and can cancel a pending request', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[
        fakeBooking(
          additionalInstructions: 'Bring ladder.',
          numberOfDays: 2,
          dailySalaryPaise: 80000,
        ),
      ],
    );
    await _pumpDetail(tester, repo);

    expect(repo.getBookingCalls, 1);
    expect(repo.lastBookingId, 'b1');
    expect(find.text('Booking Details'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(
      find.text('Waiting for the worker to accept or reject this request.'),
      findsOneWidget,
    );
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Electrician'), findsOneWidget);
    expect(find.text('Test Customer'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    expect(find.text('Fix wiring in the kitchen and hall.'), findsOneWidget);
    expect(find.text('Chennai'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('${Money.formatPaise(80000)} / day'), findsOneWidget);
    expect(
      tester.widget<PriceText>(find.byKey(const Key('booking_total'))).paise,
      160000,
    );
    expect(find.text('Bring ladder.'), findsOneWidget);

    expect(find.byKey(const Key('booking_action_cancel')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_accept')), findsNothing);
    expect(find.byKey(const Key('booking_action_reject')), findsNothing);
    expect(find.byKey(const Key('booking_action_start')), findsNothing);
    expect(find.byKey(const Key('booking_action_complete')), findsNothing);

    await tester.tap(find.byKey(const Key('booking_action_cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel booking?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking_cancel_confirm')));
    await tester.pumpAndSettle();

    expect(repo.updateBookingStatusCalls, 1);
    expect(repo.bookingStatusCalls.single.action, WorkerBookingAction.cancel);
    expect(repo.bookingStatusCalls.single.reason, isNull);
    expect(repo.bookings.single.status, WorkerBookingStatus.cancelled);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('This booking was cancelled.'), findsOneWidget);
    expect(find.byKey(const Key('booking_action_cancel')), findsNothing);
    expect(find.byKey(const Key('booking_actions_card')), findsNothing);
    expect(
      find.text('No further actions are available for this booking.'),
      findsOneWidget,
    );
    expect(find.text('Booking cancelled.'), findsOneWidget);
  });

  testWidgets('worker accepts, starts and completes work in order', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpDetail(tester, repo);

    expect(find.text('Pending'), findsOneWidget);
    expect(find.byKey(const Key('booking_action_accept')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_reject')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_cancel')), findsNothing);
    expect(find.byKey(const Key('booking_action_start')), findsNothing);
    expect(find.byKey(const Key('booking_action_complete')), findsNothing);

    await tester.tap(find.byKey(const Key('booking_action_accept')));
    await tester.pumpAndSettle();

    expect(repo.bookingStatusCalls.last.action, WorkerBookingAction.accept);
    expect(repo.bookings.single.status, WorkerBookingStatus.accepted);
    expect(find.text('Accepted'), findsOneWidget);
    expect(
      find.text('The worker accepted this request. Work has not started yet.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('booking_action_accept')), findsNothing);
    expect(find.byKey(const Key('booking_action_reject')), findsNothing);
    expect(find.byKey(const Key('booking_action_start')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_complete')), findsNothing);

    await tester.tap(find.byKey(const Key('booking_action_start')));
    await tester.pumpAndSettle();

    expect(repo.bookingStatusCalls.last.action, WorkerBookingAction.start);
    expect(repo.bookings.single.status, WorkerBookingStatus.inProgress);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Work is currently in progress.'), findsOneWidget);
    expect(find.byKey(const Key('booking_action_start')), findsNothing);
    expect(find.byKey(const Key('booking_action_complete')), findsOneWidget);

    await tester.tap(find.byKey(const Key('booking_action_complete')));
    await tester.pumpAndSettle();
    expect(find.text('Mark work as completed?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking_complete_confirm')));
    await tester.pumpAndSettle();

    expect(repo.bookingStatusCalls.last.action, WorkerBookingAction.complete);
    expect(repo.bookings.single.status, WorkerBookingStatus.completed);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Work has been completed.'), findsOneWidget);
    expect(find.byKey(const Key('booking_actions_card')), findsNothing);
    expect(
      find.text('No further actions are available for this booking.'),
      findsOneWidget,
    );
  });

  testWidgets('worker rejection requires a reason and records it', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpDetail(tester, repo);

    await tester.tap(find.byKey(const Key('booking_action_reject')));
    await tester.pumpAndSettle();
    expect(find.text('Reject request?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('booking_reject_confirm')));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a reason for rejecting this request.'),
      findsOneWidget,
    );
    expect(repo.updateBookingStatusCalls, 0);

    await tester.enterText(
      find.byKey(const Key('booking_reject_reason')),
      'Already booked on this date.',
    );
    await tester.tap(find.byKey(const Key('booking_reject_confirm')));
    await tester.pumpAndSettle();

    expect(repo.updateBookingStatusCalls, 1);
    expect(repo.bookingStatusCalls.single.action, WorkerBookingAction.reject);
    expect(
      repo.bookingStatusCalls.single.reason,
      'Already booked on this date.',
    );
    expect(repo.bookings.single.status, WorkerBookingStatus.rejected);
    expect(repo.bookings.single.statusReason, 'Already booked on this date.');
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('The worker rejected this request.'), findsOneWidget);
    expect(find.byKey(const Key('booking_status_reason')), findsOneWidget);
    expect(find.text('Reason'), findsOneWidget);
    expect(find.text('Already booked on this date.'), findsOneWidget);
    expect(find.byKey(const Key('booking_actions_card')), findsNothing);
  });

  testWidgets('customer sees no actions once work is accepted', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[
        fakeBooking(status: WorkerBookingStatus.accepted),
      ],
    );
    await _pumpDetail(tester, repo);

    expect(find.text('Accepted'), findsOneWidget);
    expect(find.byKey(const Key('booking_actions_card')), findsNothing);
    expect(
      find.text('The worker will start the work on the scheduled date.'),
      findsOneWidget,
    );
  });

  testWidgets('unknown booking status is never actionable', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[
        fakeBooking(id: 'b1', status: WorkerBookingStatus.completed),
        fakeBooking(id: 'b2', status: WorkerBookingStatus.unknown),
      ],
    );
    await _pumpDetail(tester, repo, bookingId: 'b2');

    expect(find.text('Unknown'), findsOneWidget);
    expect(
      find.text('We could not read this booking status. Refresh to try again.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('booking_actions_card')), findsNothing);
    expect(
      find.text('No further actions are available for this booking.'),
      findsOneWidget,
    );
  });

  testWidgets('failed lifecycle action shows error and keeps the booking', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[fakeBooking()],
      bookingStatusError: const ValidationFailureException(
        'Customer can only cancel a pending booking.',
      ),
    );
    await _pumpDetail(tester, repo);

    await tester.tap(find.byKey(const Key('booking_action_cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('booking_cancel_confirm')));
    await tester.pumpAndSettle();

    expect(repo.updateBookingStatusCalls, 1);
    expect(repo.bookings.single.status, WorkerBookingStatus.pending);
    final Finder error = find.byKey(const Key('booking_action_error'));
    expect(error, findsOneWidget);
    expect(
      tester.widget<Text>(error).data,
      'Customer can only cancel a pending booking.',
    );
    expect(find.text('Pending'), findsOneWidget);
    expect(find.byKey(const Key('booking_action_cancel')), findsOneWidget);
  });

  testWidgets('missing booking shows not found state', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository();
    await _pumpDetail(tester, repo, bookingId: 'missing');

    expect(find.byKey(const Key('booking_not_found')), findsOneWidget);
    expect(find.text('Booking not found'), findsOneWidget);
    expect(find.byKey(const Key('booking_detail_body')), findsNothing);
  });

  testWidgets('booking load failure shows a retryable safe error', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookingError: const ValidationFailureException(
        'Booking could not be loaded right now.',
      ),
    );
    await _pumpDetail(tester, repo);

    expect(find.byKey(const Key('booking_detail_error')), findsOneWidget);
    expect(find.text('Booking could not be loaded right now.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(const Key('booking_detail_body')), findsNothing);
  });

  testWidgets('signed-out account is asked to sign in', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: null,
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpDetail(tester, repo);

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Sign in to view this booking.'), findsOneWidget);
    expect(find.text('Booking Details'), findsOneWidget);
    expect(repo.getBookingCalls, 0);
  });

  testWidgets('customer sees next step, price breakdown and activity', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpDetail(tester, repo);

    expect(find.byKey(const Key('booking_next_step')), findsOneWidget);
    expect(find.text('Next step'), findsOneWidget);
    expect(
      find.textContaining('You can cancel this request while it is pending.'),
      findsOneWidget,
    );
    expect(find.text('Price breakdown'), findsOneWidget);
    expect(find.byKey(const Key('booking_price_card')), findsOneWidget);
    expect(find.text('Number of days'), findsOneWidget);
    expect(find.byKey(const Key('booking_activity_card')), findsOneWidget);
    expect(find.text('Request sent'), findsOneWidget);
    expect(find.text('Last updated'), findsOneWidget);
  });

  testWidgets('worker sees role-specific guidance for a pending request', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpDetail(tester, repo);

    expect(
      find.text('Accept to confirm this job, or reject it with a reason.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('choose one action. These steps cannot be undone'),
      findsOneWidget,
    );
  });

  testWidgets('booking detail fits a narrow phone width without overflow', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[
        fakeBooking(additionalInstructions: 'Bring ladder.'),
      ],
    );
    await _pumpDetail(tester, repo);

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const Key('booking_actions_card')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('booking_actions_card')), findsOneWidget);
  });
}
