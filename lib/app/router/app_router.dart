import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/env.dart';
import '../../features/admin/presentation/admin_home_screen.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/register_screen.dart';
import '../../features/cart/presentation/cart_screen.dart';
import '../../features/home/presentation/category_browse_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/orders/presentation/orders_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../core/widgets/coming_soon_screen.dart';
import '../../features/worker_hiring/presentation/screens/booking_detail_screen.dart';
import '../../features/worker_hiring/presentation/screens/find_workers_screen.dart';
import '../../features/worker_hiring/presentation/screens/hire_worker_screen.dart';
import '../../features/worker_hiring/presentation/screens/marketplace_home_screen.dart';
import '../../features/worker_hiring/presentation/screens/worker_public_profile_screen.dart';
import '../../features/worker_hiring/presentation/screens/worker_registration_screen.dart';
import 'app_routes.dart';

/// Listens to Supabase auth state changes so the router re-evaluates redirects.
class _AuthStateListenable extends ChangeNotifier {
  _AuthStateListenable() {
    if (Env.hasSupabaseConfig) {
      Supabase.instance.client.auth.onAuthStateChange.listen((_) {
        notifyListeners();
      });
    }
  }
}

// Add this helper function
bool isAuthRoute(String path) {
  return path == AppRoutes.login ||
      path == AppRoutes.register ||
      path == AppRoutes.forgotPassword;
}

/// Single source of truth for the app router.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((ref) {
  final authListenable = _AuthStateListenable();

  bool isLoggedIn() {
    if (!Env.hasSupabaseConfig) return false;
    try {
      return Supabase.instance.client.auth.currentSession != null;
    } catch (_) {
      return false;
    }
  }

  final router = GoRouter(
    initialLocation: AppRoutes.login,
    refreshListenable: authListenable,
    redirect: (context, state) {
      final bool loggedIn = isLoggedIn();
      final String location = state.matchedLocation;

      // Not logged in → force to login (except auth routes themselves).
      if (!loggedIn && !isAuthRoute(location)) {
        return AppRoutes.login;
      }

      return null;
    },
    routes: <RouteBase>[
      GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(path: AppRoutes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(
        path: AppRoutes.register,
        builder: (_, _) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        builder: (_, _) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.authReset,
        builder: (context, state) => const LoginScreen(resetComplete: true),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (_, _) => const AdminHomeScreen(),
      ),
      GoRoute(path: AppRoutes.cart, builder: (_, _) => const CartScreen()),
      GoRoute(path: AppRoutes.orders, builder: (_, _) => const OrdersScreen()),
      GoRoute(
        path: AppRoutes.categories,
        builder: (_, _) => const CategoryBrowseScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (_, _) => const SettingsScreen(),
      ),
      // Work Hire marketplace. The visible entry point is behind
      // Env.workerHiringEnabled; authorization stays server-side.
      GoRoute(
        path: AppRoutes.workHire,
        builder: (_, _) => const WorkHireHomeScreen(),
      ),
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
  return router;
});
