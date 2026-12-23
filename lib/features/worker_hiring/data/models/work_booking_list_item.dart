import 'work_booking_model.dart';
import 'work_payment_model.dart';

/// A booking together with its server-owned payment row for list screens.
///
/// [payment] is null only when the payment row is missing or hidden by RLS;
/// the booking itself is still shown.
class WorkBookingListItem {
  const WorkBookingListItem({required this.booking, this.payment});

  final WorkBookingModel booking;
  final WorkPaymentModel? payment;
}
