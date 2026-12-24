import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lee_shop/app/router/app_routes.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/errors/app_exception.dart';
import 'package:lee_shop/core/format/money.dart';
import 'package:lee_shop/features/worker_hiring/data/models/public_worker_profile_model.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/booking_detail_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/find_workers_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/hire_worker_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/worker_public_profile_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<GoRouter> _pumpFindWorkers(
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
    initialLocation: AppRoutes.workHireFindWorkers,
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

Future<void> _setLocation(WidgetTester tester, String value) async {
  await tester.enterText(
    find.byKey(const Key('worker_filter_location')),
    value,
  );
}

Future<void> _setMinSalary(WidgetTester tester, String value) async {
  await tester.enterText(
    find.byKey(const Key('worker_filter_min_salary')),
    value,
  );
}

Future<void> _setMaxSalary(WidgetTester tester, String value) async {
  await tester.enterText(
    find.byKey(const Key('worker_filter_max_salary')),
    value,
  );
}

Future<void> _tapSearch(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('worker_filter_search')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists public worker details and handles an empty result', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(
          id: 'w1',
          fullName: 'Ravi Kumar',
          primarySkill: 'Electrician',
          additionalSkills: const <String>['Plumber', 'Painter'],
          expectedDailySalaryPaise: 80000,
          workLocation: 'Chennai',
          yearsExperience: 5,
        ),
      ],
    );
    await _pumpFindWorkers(tester, repo);

    expect(repo.publicSearchCalls, 1);
    expect(repo.publicSearchRequests.single.page, 0);
    expect(repo.publicSearchRequests.single.pageSize, 10);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('Electrician'), findsOneWidget);
    expect(find.text('Also: Plumber, Painter'), findsOneWidget);
    expect(find.text('Chennai'), findsOneWidget);
    expect(find.text('5 years experience'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text(Money.formatPaise(80000)), findsOneWidget);
    expect(find.text('Showing 1 available worker'), findsOneWidget);
    expect(find.text('9876543210'), findsNothing);

    await _setLocation(tester, 'Nowhere');
    await _tapSearch(tester);

    expect(find.byKey(const Key('find_workers_empty')), findsOneWidget);
    expect(find.text('No workers found'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsNothing);
    expect(find.byKey(const Key('find_workers_empty_clear')), findsOneWidget);

    await tester.tap(find.byKey(const Key('find_workers_empty_clear')));
    await tester.pumpAndSettle();

    expect(find.text('Ravi Kumar'), findsOneWidget);
    final request = repo.publicSearchRequests.last;
    expect(request.skill, isNull);
    expect(request.locationQuery, isNull);
    expect(request.minSalaryPaise, isNull);
    expect(request.maxSalaryPaise, isNull);
  });

  testWidgets(
    'filters by skill, location and salary bounds converted to paise',
    (WidgetTester tester) async {
      final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
        publicWorkers: <PublicWorkerProfileModel>[
          fakePublicWorker(
            id: 'w1',
            fullName: 'Ravi Kumar',
            primarySkill: 'Electrician',
            additionalSkills: const <String>['Plumber'],
            expectedDailySalaryPaise: 80000,
            workLocation: 'Chennai',
          ),
          fakePublicWorker(
            id: 'w2',
            fullName: 'Meena S',
            primarySkill: 'Carpenter',
            additionalSkills: const <String>[],
            expectedDailySalaryPaise: 120000,
            workLocation: 'Madurai',
          ),
          fakePublicWorker(
            id: 'w3',
            fullName: 'Arun P',
            primarySkill: 'Plumber',
            additionalSkills: const <String>[],
            expectedDailySalaryPaise: 120000,
            workLocation: 'Chennai',
          ),
        ],
      );
      await _pumpFindWorkers(tester, repo);
      expect(find.text('Showing 3 available workers'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker_filter_skill')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Plumber').last);
      await tester.pumpAndSettle();
      await _setLocation(tester, 'Chennai');
      await _setMinSalary(tester, '700');
      await _setMaxSalary(tester, '900');
      await _tapSearch(tester);

      final request = repo.publicSearchRequests.last;
      expect(request.skill, 'Plumber');
      expect(request.locationQuery, 'Chennai');
      expect(request.minSalaryPaise, 70000);
      expect(request.maxSalaryPaise, 90000);
      expect(request.page, 0);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Meena S'), findsNothing);
      expect(find.text('Arun P'), findsNothing);
      expect(find.text('Showing 1 available worker'), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker_filter_clear')));
      await tester.pumpAndSettle();

      final cleared = repo.publicSearchRequests.last;
      expect(cleared.skill, isNull);
      expect(cleared.locationQuery, isNull);
      expect(cleared.minSalaryPaise, isNull);
      expect(cleared.maxSalaryPaise, isNull);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Meena S'), findsOneWidget);
      expect(find.text('Arun P'), findsOneWidget);
    },
  );

  testWidgets('invalid salary filters are rejected before calling the server', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpFindWorkers(tester, repo);
    expect(repo.publicSearchCalls, 1);

    await _setMinSalary(tester, 'abc');
    await _tapSearch(tester);

    Finder error = find.byKey(const Key('worker_filter_error'));
    expect(error, findsOneWidget);
    expect(
      tester.widget<Text>(error).data,
      'Enter a valid minimum daily salary up to ₹1,00,000.',
    );
    expect(repo.publicSearchCalls, 1);

    await _setMinSalary(tester, '900');
    await _setMaxSalary(tester, '500');
    await _tapSearch(tester);

    error = find.byKey(const Key('worker_filter_error'));
    expect(
      tester.widget<Text>(error).data,
      'Minimum salary cannot be more than maximum salary.',
    );
    expect(repo.publicSearchCalls, 1);

    await _setMaxSalary(tester, 'abc');
    await _tapSearch(tester);

    error = find.byKey(const Key('worker_filter_error'));
    expect(
      tester.widget<Text>(error).data,
      'Enter a valid maximum daily salary up to ₹1,00,000.',
    );
    expect(repo.publicSearchCalls, 1);
  });

  testWidgets('loads the next page and appends workers', (
    WidgetTester tester,
  ) async {
    final List<PublicWorkerProfileModel> workers =
        List<PublicWorkerProfileModel>.generate(
          12,
          (int index) => fakePublicWorker(
            id: 'w${index + 1}',
            fullName: 'Worker ${index + 1}',
          ),
        );
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: workers,
    );
    await _pumpFindWorkers(tester, repo);

    expect(find.text('Worker 10'), findsOneWidget);
    expect(find.text('Worker 11'), findsNothing);
    expect(find.text('Showing 10 available workers'), findsOneWidget);
    expect(find.byKey(const Key('find_workers_load_more')), findsOneWidget);

    await tester.tap(find.byKey(const Key('find_workers_load_more')));
    await tester.pumpAndSettle();

    expect(repo.publicSearchRequests, hasLength(2));
    expect(repo.publicSearchRequests.last.page, 1);
    expect(repo.publicSearchRequests.last.pageSize, 10);
    expect(find.text('Worker 1'), findsOneWidget);
    expect(find.text('Worker 11'), findsOneWidget);
    expect(find.text('Worker 12'), findsOneWidget);
    expect(find.text('Showing 12 available workers'), findsOneWidget);
    expect(find.byKey(const Key('find_workers_load_more')), findsNothing);
  });

  testWidgets('load more failure keeps results and can be retried', (
    WidgetTester tester,
  ) async {
    final List<PublicWorkerProfileModel> workers =
        List<PublicWorkerProfileModel>.generate(
          12,
          (int index) => fakePublicWorker(
            id: 'w${index + 1}',
            fullName: 'Worker ${index + 1}',
          ),
        );
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: workers,
    );
    await _pumpFindWorkers(tester, repo);

    repo.publicSearchError = const NetworkException();
    await tester.tap(find.byKey(const Key('find_workers_load_more')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('find_workers_load_more_error')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Could not reach Lee_shop. Check your internet connection and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Worker 11'), findsNothing);
    expect(find.text('Worker 1'), findsOneWidget);
    expect(find.byKey(const Key('find_workers_load_more')), findsOneWidget);

    repo.publicSearchError = null;
    await tester.tap(find.byKey(const Key('find_workers_load_more')));
    await tester.pumpAndSettle();

    expect(repo.publicSearchRequests, hasLength(3));
    expect(repo.publicSearchRequests.last.page, 1);
    expect(find.text('Worker 11'), findsOneWidget);
    expect(find.text('Showing 12 available workers'), findsOneWidget);
  });

  testWidgets('initial search error offers retry', (WidgetTester tester) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(fullName: 'Ravi Kumar'),
      ],
      publicSearchError: const NetworkException(),
    );
    await _pumpFindWorkers(tester, repo);

    expect(find.byKey(const Key('find_workers_error')), findsOneWidget);
    expect(find.text('Could not load workers'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsNothing);

    repo.publicSearchError = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(repo.publicSearchCalls, 2);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.byKey(const Key('find_workers_error')), findsNothing);
  });

  testWidgets(
    'worker card opens profile, preserves search and opens hire form',
    (WidgetTester tester) async {
      final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
        publicWorkers: <PublicWorkerProfileModel>[
          fakePublicWorker(
            id: 'w1',
            fullName: 'Ravi Kumar',
            primarySkill: 'Electrician',
            additionalSkills: const <String>['Plumber', 'Painter'],
            description: 'Wiring and electrical repairs.',
            expectedDailySalaryPaise: 80000,
            workLocation: 'Chennai',
            yearsExperience: 5,
          ),
        ],
      );
      final GoRouter router = await _pumpFindWorkers(tester, repo);

      await _setLocation(tester, 'Chennai');
      await _tapSearch(tester);
      expect(repo.publicSearchCalls, 2);

      await tester.tap(find.byKey(const Key('worker_card_w1')));
      await tester.pumpAndSettle();

      expect(find.byType(WorkerPublicProfileScreen), findsOneWidget);
      expect(repo.publicProfileCalls, 1);
      expect(repo.lastPublicProfileId, 'w1');
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Electrician'), findsWidgets);
      expect(find.text('Plumber, Painter'), findsOneWidget);
      expect(find.text('Wiring and electrical repairs.'), findsOneWidget);
      expect(find.text('Available for work'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('9876543210'), findsNothing);
      expect(find.byKey(const Key('worker_hire_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('worker_hire_button')));
      await tester.pumpAndSettle();
      expect(find.byType(HireWorkerScreen), findsOneWidget);
      expect(find.byKey(const Key('booking_work_description')), findsOneWidget);
      expect(find.text('Hiring is coming soon.'), findsNothing);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(WorkerPublicProfileScreen), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();

      expect(find.byType(FindWorkersScreen), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(repo.publicSearchCalls, 2);
      final TextFormField locationField = tester.widget<TextFormField>(
        find.descendant(
          of: find.byKey(const Key('worker_filter_location')),
          matching: find.byType(TextFormField),
        ),
      );
      expect(locationField.controller?.text, 'Chennai');
    },
  );

  testWidgets('missing public profile shows an unavailable state', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository();
    final GoRouter router = await _pumpFindWorkers(tester, repo);

    router.go(AppRoutes.workHireWorkerProfilePath('missing'));
    await tester.pumpAndSettle();

    expect(find.byType(WorkerPublicProfileScreen), findsOneWidget);
    expect(find.byKey(const Key('worker_profile_unavailable')), findsOneWidget);
    expect(find.text('Worker unavailable'), findsOneWidget);
    expect(find.text('Back to Find Workers'), findsOneWidget);

    await tester.tap(find.text('Back to Find Workers'));
    await tester.pumpAndSettle();
    expect(find.byType(FindWorkersScreen), findsOneWidget);
  });

  testWidgets('signed-out account is asked to sign in', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      currentUserId: null,
      publicWorkers: <PublicWorkerProfileModel>[fakePublicWorker()],
    );
    await _pumpFindWorkers(tester, repo);

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.byKey(const Key('worker_filter_search')), findsNothing);
    expect(repo.publicSearchCalls, 0);
  });

  testWidgets('filters and worker card fit a narrow phone width', (
    WidgetTester tester,
  ) async {
    final FakeWorkerHiringRepository repo = FakeWorkerHiringRepository(
      publicWorkers: <PublicWorkerProfileModel>[
        fakePublicWorker(
          id: 'w1',
          fullName: 'Ravi Kumar',
          primarySkill: 'Electrician',
          additionalSkills: const <String>['Plumber', 'Painter'],
          expectedDailySalaryPaise: 80000,
          workLocation: 'Chennai',
          yearsExperience: 5,
        ),
      ],
    );
    await _pumpFindWorkers(tester, repo);

    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1.0;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('worker_filter_card')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('worker_card_w1')),
      250,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('find_workers_list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('worker_card_w1')), findsOneWidget);
  });
}
