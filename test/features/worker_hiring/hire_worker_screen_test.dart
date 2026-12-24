import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lee_shop/app/router/app_routes.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/core/format/money.dart';
import 'package:lee_shop/core/widgets/price_text.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_booking_status.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_payment_method.dart';
import 'package:lee_shop/features/worker_hiring/domain/worker_verification_status.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/booking_detail_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/find_workers_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/hire_worker_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/worker_public_profile_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<GoRouter> _pumpHire(
  WidgetTester tester,
  FakeWorkerHiringRepository repo, {
  String workerId = 'w1',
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
    initialLocation: AppRoutes.workHireHireWorkerPath(workerId),
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workHireFindWorkers,
        builder: (_, _) => const FindWorkersScreen(),
      ),
      GoRoute(
        path: AppRoutes.workHireHireWorker,
        builder: (_, GoRouterState state) =>
            HireWorkerScreen(workerId: state.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: AppRoutes.workHireWorkerProfile,
        builder: (_, GoRouterState state) => WorkerPublicProfileScreen(
          workerId: state.pathParameters['id'] ?? '',
        ),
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

Future<void> _pickToday(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('booking_pick_date')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> _fillValidForm(
  WidgetTester tester, {
  String description = 'Fix wiring in the kitchen and hall.',
  String location = 'Chennai',
  String days = '3',
  String contact = '9876543210',
  String instructions = 'Bring ladder.',
}) async {
  await tester.enterText(
    find.byKey(const Key('booking_work_description')),
    description,
  );
  await tester.enterText(
    find.byKey(const Key('booking_work_location')),
    location,
  );
  await tester.enterText(find.byKey(const Key('booking_number_of_days')), days);
  await tester.enterText(
    find.byKey(const Key('booking_contact_number')),
    contact,
  );
  await tester.enterText(
    find.byKey(const Key('booking_additional_instructions')),
    instructions,
  );
  await tester.pump();
  await _pickToday(tester);
}

void main() {
  testWidgets('empty submit shows validation errors and calls nothing', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpHire(tester, repo);

    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Describe the work in at least 5 characters'),
      findsOneWidget,
    );
    expect(find.text('Enter the work location'), findsOneWidget);
    expect(find.text('Select a work date.'), findsOneWidget);
    expect(find.text('Enter your phone number'), findsOneWidget);
    expect(repo.createBookingCalls, 0);
  });

  testWidgets('invalid field values are rejected before any request', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpHire(tester, repo);

    await tester.enterText(
      find.byKey(const Key('booking_work_description')),
      'abc',
    );
    await tester.enterText(find.byKey(const Key('booking_work_location')), 'a');
    await tester.enterText(
      find.byKey(const Key('booking_number_of_days')),
      '31',
    );
    await tester.enterText(
      find.byKey(const Key('booking_contact_number')),
      '12345',
    );
    await tester.enterText(
      find.byKey(const Key('booking_additional_instructions')),
      List<String>.filled(1001, 'a').join(),
    );
    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Describe the work in at least 5 characters'),
      findsOneWidget,
    );
    expect(find.text('Enter the work location'), findsOneWidget);
    expect(
      find.text('Enter a number of days between 1 and 30'),
      findsOneWidget,
    );
    expect(find.text('Enter a valid 10-digit mobile number'), findsOneWidget);
    expect(find.text('Use 1000 characters or fewer'), findsOneWidget);
    expect(find.text('Select a work date.'), findsOneWidget);
    expect(repo.createBookingCalls, 0);
  });

  testWidgets('estimated total updates as the number of days changes', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(expectedDailySalaryPaise: 80000),
      ],
    );
    await _pumpHire(tester, repo);

    PriceText total = tester.widget<PriceText>(
      find.byKey(const Key('booking_estimated_total')),
    );
    expect(total.paise, 80000);

    await tester.enterText(
      find.byKey(const Key('booking_number_of_days')),
      '4',
    );
    await tester.pump();

    total = tester.widget<PriceText>(
      find.byKey(const Key('booking_estimated_total')),
    );
    expect(total.paise, 320000);
    expect(find.text(Money.formatPaise(320000)), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('booking_number_of_days')),
      '0',
    );
    await tester.pump();
    expect(
      find.text('Enter a valid number of days to see an estimate.'),
      findsOneWidget,
    );
  });

  testWidgets('valid form creates a pending booking and opens its details', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(
          id: 'w1',
          fullName: 'Ravi Kumar',
          expectedDailySalaryPaise: 80000,
        ),
      ],
    );
    await _pumpHire(tester, repo);

    await _fillValidForm(tester, contact: '+91 98765 43210');
    await tester.tap(find.byKey(const Key('booking_payment_upi')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pumpAndSettle();

    expect(repo.createBookingCalls, 1);
    final input = repo.lastBookingInput!;
    final DateTime now = DateTime.now();
    expect(input.workerProfileId, 'w1');
    expect(input.workDescription, 'Fix wiring in the kitchen and hall.');
    expect(input.workLocation, 'Chennai');
    expect(input.workDate, DateTime(now.year, now.month, now.day));
    expect(input.numberOfDays, 3);
    expect(input.contactNumber, '9876543210');
    expect(input.additionalInstructions, 'Bring ladder.');
    expect(input.paymentMethod, WorkerPaymentMethod.upi);

    expect(find.byType(BookingDetailScreen), findsOneWidget);
    expect(find.text('Booking Details'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.byKey(const Key('booking_payment_card')), findsOneWidget);
    expect(find.text('Payment pending'), findsOneWidget);
    expect(
      tester.widget<PriceText>(find.byKey(const Key('booking_total'))).paise,
      240000,
    );
    expect(
      tester.widget<PriceText>(find.byKey(const Key('payment_amount'))).paise,
      240000,
    );
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Bring ladder.'), findsOneWidget);
    expect(find.byKey(const Key('booking_action_cancel')), findsOneWidget);
    expect(find.byKey(const Key('booking_action_accept')), findsNothing);
    expect(find.text('Hire request sent to Ravi Kumar.'), findsOneWidget);
    expect(repo.bookings.single.status, WorkerBookingStatus.pending);
  });

  testWidgets('server error keeps the form open and shows safe copy', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
      createBookingError: const ValidationFailureException(
        'You already have an active booking for this worker on that date.',
      ),
    );
    await _pumpHire(tester, repo);

    await _fillValidForm(tester);
    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pumpAndSettle();

    expect(repo.createBookingCalls, 1);
    expect(find.byType(HireWorkerScreen), findsOneWidget);
    expect(repo.bookings, isEmpty);
    final Finder error = find.byKey(const Key('booking_submit_error'));
    expect(error, findsOneWidget);
    expect(
      tester.widget<Text>(error).data,
      'You already have an active booking for this worker on that date.',
    );
  });

  testWidgets('duplicate submit taps while in flight only create once', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      delay: const Duration(milliseconds: 200),
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpHire(tester, repo);

    await _fillValidForm(tester);
    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.tap(find.byKey(const Key('booking_submit')));
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pumpAndSettle();

    expect(repo.createBookingCalls, 1);
    expect(find.byType(BookingDetailScreen), findsOneWidget);
  });

  testWidgets('signed-out customer is asked to sign in', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: null,
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpHire(tester, repo);

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byKey(const Key('hire_worker_form')), findsNothing);
    expect(repo.publicProfileCalls, 0);
  });

  testWidgets('missing or unavailable worker shows unavailable state', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository();
    await _pumpHire(tester, repo);

    expect(find.byKey(const Key('hire_worker_unavailable')), findsOneWidget);
    expect(find.text('Worker unavailable'), findsOneWidget);
    expect(find.byKey(const Key('hire_worker_form')), findsNothing);
  });

  testWidgets('unavailable public profile cannot be hired from this route', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(id: 'w1', isAvailable: false),
      ],
    );
    await _pumpHire(tester, repo);

    expect(find.byKey(const Key('hire_worker_unavailable')), findsOneWidget);
    expect(find.byKey(const Key('hire_worker_form')), findsNothing);
  });

  testWidgets('worker cannot hire their own profile', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      profile: fakeWorker(id: 'w1', status: WorkerVerificationStatus.approved),
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker(id: 'w1')],
    );
    await _pumpHire(tester, repo);

    expect(find.byKey(const Key('hire_worker_self')), findsOneWidget);
    expect(find.text('This is your worker profile'), findsOneWidget);
    expect(find.text('You cannot hire yourself.'), findsOneWidget);
    expect(find.byKey(const Key('hire_worker_form')), findsNothing);
  });

  testWidgets('worker profile load failure shows a retryable error', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
      publicProfileError: const ValidationFailureException(
        'Worker could not be loaded right now.',
      ),
    );
    await _pumpHire(tester, repo);

    expect(find.byKey(const Key('hire_worker_profile_error')), findsOneWidget);
    expect(find.text('Worker could not be loaded right now.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('hire form shows payment guidance, breakdown and terms', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(expectedDailySalaryPaise: 80000),
      ],
    );
    await _pumpHire(tester, repo);

    expect(find.text('Job details'), findsOneWidget);
    expect(find.text('Before you send'), findsOneWidget);
    expect(
      find.text(
        'Pay the worker in cash after the work. The worker marks it as '
        'received in the app.',
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('booking_number_of_days')),
      '4',
    );
    await tester.pump();
    expect(
      find.text(
        '${Money.formatPaise(80000)} × 4 days. '
        'Final total is confirmed by the server on submit.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<PriceText>(find.byKey(const Key('booking_estimated_total')))
          .paise,
      320000,
    );

    await tester.tap(find.byKey(const Key('booking_payment_upi')));
    await tester.pump();
    expect(
      find.textContaining('Keep the transaction reference'),
      findsOneWidget,
    );
    expect(
      find.textContaining('The worker records receipt in the app.'),
      findsOneWidget,
    );
  });

  testWidgets('hire form fits a narrow phone width without overflow', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpHire(tester, repo);

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byKey(const Key('booking_submit')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('booking_submit')), findsOneWidget);
  });
}
