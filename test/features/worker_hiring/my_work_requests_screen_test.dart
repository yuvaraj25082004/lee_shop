import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lee_shop/app/router/app_routes.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/core/format/money.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_booking_model.dart';
import 'package:lee_shop/features/worker_hiring/data/models/work_payment_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_status.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/booking_detail_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/my_work_requests_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/worker_registration_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<GoRouter> _pumpMyRequests(
  WidgetTester tester,
  FakeWorkerHiringRepository repo,
) async {
  tester.view.physicalSize = const Size(1400, 6000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final ProviderContainer container = ProviderContainer(
    overrides: [workerHiringRepositoryProvider.overrideWithValue(repo)],
  );
  addTearDown(container.dispose);

  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.workHireMyWorkRequests,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workHireMyWorkRequests,
        builder: (_, _) => const MyWorkRequestsScreen(),
      ),
      GoRoute(
        path: AppRoutes.workHireRegister,
        builder: (_, _) => const WorkerRegistrationScreen(),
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
  return router;
}

void main() {
  testWidgets('lists only requests assigned to the signed-in worker', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[
        fakeBooking(
          id: 'b1',
          customerName: 'Test Customer',
          workerUserId: 'worker_user_w1',
          status: WorkerBookingStatus.pending,
        ),
        fakeBooking(
          id: 'b2',
          customerName: 'Priya Ramesh',
          workerUserId: 'worker_user_w1',
          paymentMethod: WorkerPaymentMethod.upi,
          status: WorkerBookingStatus.accepted,
        ),
        fakeBooking(
          id: 'b3',
          customerName: 'Someone Else',
          customerId: 'worker_user_w1',
          workerUserId: 'worker_user_other',
          status: WorkerBookingStatus.pending,
        ),
      ],
      payments: <WorkPaymentModel>[
        fakePayment(
          id: 'p1',
          bookingId: 'b1',
          amountPaise: 160000,
          paymentMethod: WorkerPaymentMethod.cash,
          status: WorkerPaymentStatus.pending,
        ),
        fakePayment(
          id: 'p2',
          bookingId: 'b2',
          amountPaise: 90000,
          paymentMethod: WorkerPaymentMethod.upi,
          status: WorkerPaymentStatus.received,
          receivedAt: DateTime.utc(2026, 1, 3, 10),
          receivedBy: 'worker_user_w1',
        ),
      ],
    );
    await _pumpMyRequests(tester, repo);

    expect(repo.listMyWorkRequestsCalls, 1);
    expect(find.byType(MyWorkRequestsScreen), findsOneWidget);
    expect(find.byKey(const Key('my_work_request_card_b1')), findsOneWidget);
    expect(find.byKey(const Key('my_work_request_card_b2')), findsOneWidget);
    expect(find.byKey(const Key('my_work_request_card_b3')), findsNothing);
    expect(find.text('Requested by Test Customer'), findsOneWidget);
    expect(find.text('Requested by Priya Ramesh'), findsOneWidget);
    expect(find.text('Requested by Someone Else'), findsNothing);
    expect(
      find.text(
        '${Money.formatPaise(160000)} · Cash · '
        '${WorkerPaymentStatus.pending.label}',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '${Money.formatPaise(90000)} · UPI · '
        '${WorkerPaymentStatus.received.label}',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('my_work_request_card_b1')));
    await tester.pumpAndSettle();
    expect(find.byType(BookingDetailScreen), findsOneWidget);
    expect(find.byKey(const Key('booking_action_accept')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_reject')), findsOneWidget);
  });

  testWidgets('accepting a request refreshes the list when returning', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      bookings: <WorkBookingModel>[fakeBooking(workerUserId: 'worker_user_w1')],
    );
    final GoRouter router = await _pumpMyRequests(tester, repo);
    expect(repo.listMyWorkRequestsCalls, 1);

    await tester.tap(find.byKey(const Key('my_work_request_card_b1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('booking_action_accept')));
    await tester.pumpAndSettle();
    expect(repo.bookings.single.status, WorkerBookingStatus.accepted);

    router.pop();
    await tester.pumpAndSettle();
    expect(repo.listMyWorkRequestsCalls, 2);
    expect(find.byType(MyWorkRequestsScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('my_work_request_card_b1')),
        matching: find.text('Accepted'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('my_work_request_card_b1')),
        matching: find.text('Pending'),
      ),
      findsNothing,
    );
  });

  testWidgets('empty state links to worker registration', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
    );
    await _pumpMyRequests(tester, repo);

    expect(find.byKey(const Key('my_work_requests_empty')), findsOneWidget);
    expect(find.text('No work requests yet'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    await tester.tap(find.byKey(const Key('my_work_requests_register')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkerRegistrationScreen), findsOneWidget);
  });

  testWidgets('failed load shows a safe error and retry refetches', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'worker_user_w1',
      myWorkRequestsError: const UnexpectedException(cause: 'network down'),
      bookings: <WorkBookingModel>[fakeBooking(workerUserId: 'worker_user_w1')],
    );
    await _pumpMyRequests(tester, repo);

    expect(find.byKey(const Key('my_work_requests_error')), findsOneWidget);
    expect(find.text('Could not load work requests'), findsOneWidget);
    expect(repo.listMyWorkRequestsCalls, 1);

    repo.myWorkRequestsError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my_work_requests_error')), findsNothing);
    expect(find.byKey(const Key('my_work_request_card_b1')), findsOneWidget);
    expect(repo.listMyWorkRequestsCalls, 2);
  });

  testWidgets('signed-out account is asked to sign in', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: null,
    );
    await _pumpMyRequests(tester, repo);

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(repo.listMyWorkRequestsCalls, 0);
  });
}
