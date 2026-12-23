/// Named application routes.
abstract final class AppRoutes {
  static const String home = '/home';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String authReset = '/auth-reset';
  static const String settings = '/settings';
  static const String admin = '/admin';
  static const String cart = '/cart';
  static const String orders = '/orders';
  static const String categories = '/categories';

  // Work Hire marketplace: landing and feature sections.
  static const String workHire = '/work-hire';
  static const String workHireFindWorkers = '/work-hire/find-workers';
  static const String workHireWorkerProfile = '/work-hire/worker/:id';
  static const String workHireHireWorker = '/work-hire/worker/:id/hire';
  static const String workHireBookingDetail = '/work-hire/bookings/:id';
  static const String workHireRegister = '/work-hire/register';
  static const String workHireMyBookings = '/work-hire/my-bookings';
  static const String workHireMyWorkRequests = '/work-hire/my-work-requests';

  /// Builds the public worker profile path for [workerId].
  static String workHireWorkerProfilePath(String workerId) =>
      '/work-hire/worker/${Uri.encodeComponent(workerId)}';

  /// Builds the hire form path for [workerId].
  static String workHireHireWorkerPath(String workerId) =>
      '/work-hire/worker/${Uri.encodeComponent(workerId)}/hire';

  /// Builds the booking detail path for [bookingId].
  static String workHireBookingDetailPath(String bookingId) =>
      '/work-hire/bookings/${Uri.encodeComponent(bookingId)}';
}
