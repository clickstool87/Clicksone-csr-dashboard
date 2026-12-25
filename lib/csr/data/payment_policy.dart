import 'package:cloud_firestore/cloud_firestore.dart';

import '../../features/orders/models/service_order.dart';

/// The order is no longer in the state the CSR was looking at, e.g. the
/// client cancelled it a moment ago. Nothing was changed.
class OrderChangedException implements Exception {
  const OrderChangedException();
}

/// The client was already reminded to pay less than [reminderGap] ago.
class ReminderTooSoonException implements Exception {
  const ReminderTooSoonException();
}

/// The shortest time between two payment reminders for one order.
const reminderGap = Duration(hours: 24);

/// Whether the team may send a payment reminder for [order] now.
bool canRemind(ServiceOrder order, {DateTime? now}) {
  final last = order.lastReminderAt;
  return order.awaitsPayment &&
      (last == null || (now ?? DateTime.now()).difference(last) >= reminderGap);
}

/// How long a client has to pay for an accepted offer. Off (0 days) unless
/// the build sets `PAYMENT_EXPIRY_DAYS`. Nothing is ever cancelled by
/// itself: when it is on, a CSR gets a "Cancel expired order" button.
/// This is not the offer's own expiry (the time to accept it).
class PaymentExpiry {
  const PaymentExpiry({
    this.days = const int.fromEnvironment('PAYMENT_EXPIRY_DAYS'),
  });

  final int days;

  bool get enabled => days > 0;

  /// Unpaid past the deadline. Never for an order that is paid or moving, or
  /// where the client asked to pay and a payment may be on its way.
  bool isExpired(ServiceOrder order, {DateTime? now}) {
    if (!enabled || !order.awaitsPayment) return false;
    if (order.isPaid || order.paymentRequested) return false;
    final deadline =
        order.paymentDueAt ?? order.createdAt.add(Duration(days: days));
    return (now ?? DateTime.now()).isAfter(deadline);
  }
}

/// Where automatic payment reminders can be plugged in later. They need a
/// server that runs on a schedule, so today's version does nothing and
/// reminders are sent by hand.
abstract interface class ReminderSchedule {
  /// The client was reminded by hand; the next reminder may be planned.
  Future<void> reminded(ServiceOrder order);

  /// The order was paid or cancelled: no more reminders.
  Future<void> stop(String orderId);
}

class NoReminderSchedule implements ReminderSchedule {
  const NoReminderSchedule();

  @override
  Future<void> reminded(ServiceOrder order) async {}

  @override
  Future<void> stop(String orderId) async {}
}

/// Runs [change] as a Firestore transaction and lets its own exceptions
/// through. In the browser, Firestore hands an exception thrown inside a
/// transaction back as a JavaScript error, which no `on Exception` catches.
Future<void> runOrderTransaction(
  FirebaseFirestore db,
  Future<void> Function(Transaction transaction) change,
) async {
  Exception? thrown;
  try {
    await db.runTransaction((transaction) async {
      thrown = null;
      try {
        await change(transaction);
      } on Exception catch (error) {
        thrown = error;
        rethrow;
      }
    });
  } catch (_) {
    final original = thrown;
    if (original != null) throw original;
    rethrow;
  }
}
