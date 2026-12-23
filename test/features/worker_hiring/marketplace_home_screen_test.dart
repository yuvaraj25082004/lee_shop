import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lee_shop/app/router/app_routes.dart';
import 'package:lee_shop/app/theme/app_theme.dart';
import 'package:lee_shop/core/widgets/coming_soon_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/providers/worker_hiring_providers.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/find_workers_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/marketplace_home_screen.dart';
import 'package:lee_shop/features/worker_hiring/presentation/screens/worker_registration_screen.dart';

import 'fake_worker_hiring_repository.dart';

Future<GoRouter> _pumpWorkHireRouter(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final ProviderContainer container = ProviderContainer(
    overrides: [
      workerHiringRepositoryProvider.overrideWithValue(
        FakeWorkerHiringRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);

  // The app router redirects signed-out users to login, which cannot be
  // bypassed in widget tests. Mount the same Work Hire routes directly.
  final GoRouter router = GoRouter(
    initialLocation: AppRoutes.workHire,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workHire,
        builder: (_, _) => const WorkHireHomeScreen(),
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
        path: AppRoutes.workHireMyBookings,
        builder: (_, _) => const ComingSoonScreen(
          title: 'My Bookings',
          description: 'Booking history and status are coming soon.',
          icon: Icons.event_note_outlined,
        ),
      ),
      GoRoute(
        path: AppRoutes.workHireMyWorkRequests,
        builder: (_, _) => const ComingSoonScreen(
          title: 'My Work Requests',
          description: 'Incoming work requests are coming soon.',
          icon: Icons.assignment_ind_outlined,
        ),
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
  router.go(AppRoutes.workHire);
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('Work Hire landing shows all four sections', (
    WidgetTester tester,
  ) async {
    await _pumpWorkHireRouter(tester);

    expect(find.byType(WorkHireHomeScreen), findsOneWidget);
    expect(find.text('Work Hire'), findsOneWidget);
    expect(find.text('Find Workers'), findsOneWidget);
    expect(find.text('Register as Worker'), findsOneWidget);
    expect(find.text('My Bookings'), findsOneWidget);
    expect(find.text('My Work Requests'), findsOneWidget);
  });

  testWidgets('Find Workers entry opens the search screen', (
    WidgetTester tester,
  ) async {
    await _pumpWorkHireRouter(tester);

    await tester.tap(find.byKey(const Key('work_hire_find_workers_card')));
    await tester.pumpAndSettle();

    expect(find.byType(FindWorkersScreen), findsOneWidget);
    expect(find.text('Find Workers'), findsWidgets);
    expect(find.byType(ComingSoonScreen), findsNothing);
  });

  testWidgets('placeholder landing entries open their routes', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await _pumpWorkHireRouter(tester);

    Future<void> expectPlaceholder(String cardKey, String title) async {
      router.go(AppRoutes.workHire);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key(cardKey)));
      await tester.pumpAndSettle();

      expect(find.byType(ComingSoonScreen), findsOneWidget);
      expect(find.text(title), findsWidgets);
    }

    await expectPlaceholder('work_hire_my_bookings_card', 'My Bookings');
    await expectPlaceholder('work_hire_my_requests_card', 'My Work Requests');

    router.go(AppRoutes.workHire);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('work_hire_register_card')));
    await tester.pumpAndSettle();

    expect(find.byType(WorkerRegistrationScreen), findsOneWidget);
    expect(find.text('Register as Worker'), findsWidgets);
  });
}
