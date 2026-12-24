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
import 'package:lee_shop/features/worker_hiring/presentation/screens/find_workers_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/my_bookings_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/worker_registration_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<GoRouter> _pumpMyBookings(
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
    initialLocation: AppRoutes.workHireMyBookings,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workHireMyBookings,
        builder: (_, _) => const MyBookingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.workHireFindWorkers,
        builder: (_, _) => const FindWorkersScreen(),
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
  testWidgets('lists only the customer own bookings with payment summaries', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: 'u1',
      bookings: <WorkBookingModel>[
        fakeBooking(
          id: 'b1',
          customerId: 'u1',
          workerName: 'Ravi Kumar',
          status: WorkerBookingStatus.pending,
        ),
        fakeBooking(
          id: 'b2',
          customerId: 'u1',
          workerName: 'Suresh Plumber',
          workerPrimarySkill: 'Plumber',
          paymentMethod: WorkerPaymentMethod.upi,
          status: WorkerBookingStatus.completed,
        ),
        fakeBooking(
          id: 'b3',
          customerId: 'u2',
          customerName: 'Other Customer',
          workerUserId: 'u1',
          workerName: 'Someone Else',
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
    final GoRouter router = await _pumpMyBookings(tester, repo);

    expect(repo.listMyBookingsCalls, 1);
    expect(find.byType(MyBookingsScreen), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b1')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b2')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b3')), findsNothing);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Suresh Plumber'), findsOneWidget);
    expect(find.text('Other Customer'), findsNothing);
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

    await tester.tap(find.byKey(const Key('my_booking_card_b1')));
    await tester.pumpAndSettle();
    expect(find.byType(BookingDetailScreen), findsOneWidget);
    expect(find.text('Booking Details'), findsOneWidget);
    expect(router.canPop(), isTrue);
  });

  testWidgets('status filter narrows bookings and can be cleared', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      bookings: <WorkBookingModel>[
        fakeBooking(id: 'b1', status: WorkerBookingStatus.pending),
        fakeBooking(id: 'b2', status: WorkerBookingStatus.completed),
      ],
    );
    await _pumpMyBookings(tester, repo);

    expect(find.byKey(const Key('my_booking_card_b1')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('my_bookings_filter_pending')).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my_booking_card_b1')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b2')), findsNothing);

    await tester.tap(
      find.byKey(const Key('my_bookings_filter_completed')).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my_booking_card_b1')), findsNothing);
    expect(find.byKey(const Key('my_booking_card_b2')), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('my_bookings_filter_rejected')).first,
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my_bookings_filtered_empty')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b2')), findsNothing);

    await tester.tap(find.byKey(const Key('my_bookings_clear_filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('my_booking_card_b1')), findsOneWidget);
    expect(find.byKey(const Key('my_booking_card_b2')), findsOneWidget);
  });

  testWidgets('empty state links to Find Workers', (WidgetTester tester) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository();
    await _pumpMyBookings(tester, repo);

    expect(find.byKey(const Key('my_bookings_empty')), findsOneWidget);
    expect(find.text('No bookings yet'), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);

    await tester.tap(find.byKey(const Key('my_bookings_find_workers')));
    await tester.pumpAndSettle();
    expect(find.byType(FindWorkersScreen), findsOneWidget);
  });

  testWidgets('failed load shows a safe error and retry refetches', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      myBookingsError: const UnexpectedException(cause: 'network down'),
      bookings: <WorkBookingModel>[fakeBooking()],
    );
    await _pumpMyBookings(tester, repo);

    expect(find.byKey(const Key('my_bookings_error')), findsOneWidget);
    expect(find.text('Could not load bookings'), findsOneWidget);
    expect(repo.listMyBookingsCalls, 1);

    repo.myBookingsError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('my_bookings_error')), findsNothing);
    expect(find.byKey(const Key('my_booking_card_b1')), findsOneWidget);
    expect(repo.listMyBookingsCalls, 2);

    await tester.tap(find.byKey(const Key('my_bookings_refresh_button')));
    await tester.pumpAndSettle();
    expect(repo.listMyBookingsCalls, 3);
  });

  testWidgets('signed-out account is asked to sign in', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: null,
    );
    await _pumpMyBookings(tester, repo);

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(repo.listMyBookingsCalls, 0);
  });
}
