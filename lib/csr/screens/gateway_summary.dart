import 'package:flutter/material.dart';
import '../data/csr_models.dart';

class GatewaySummary extends StatelessWidget {
  const GatewaySummary(this.order, {super.key});
  final ServiceOrder order;

  String _stamp(DateTime value) => value.toLocal().toString().substring(0, 16);

  String _reminder(DateTime? sent, DateTime? due) => sent != null
      ? 'Sent ${_stamp(sent)}'
      : due == null
      ? 'Not scheduled'
      : 'Scheduled ${_stamp(due)}';

  @override
  Widget build(BuildContext context) {
    final g = order.gateway!;
    final (label, color) = switch (order.paymentStatus) {
      'unpaid' => ('Unpaid', Colors.orange.shade900),
      'processing' => ('Processing', Colors.blue.shade800),
      'paid' => ('Paid', Colors.teal.shade800),
      'failed' => ('Failed', Colors.red.shade800),
      'refunded' => ('Refunded', Colors.purple.shade800),
      _ => ('Unconfirmed', Colors.grey.shade800),
    };
    final due = g.nextReminder;
    final active =
        order.awaitsPayment &&
        !g.review &&
        ['failed', 'unpaid'].contains(order.paymentStatus);
    return DefaultTextStyle(
      style: Theme.of(context).textTheme.bodySmall!,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text(
            'Card payment · $label',
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          Text(
            '${order.currency} ${order.price} · ${g.provider ?? "Bank pending"}',
          ),
          if (g.review) const Text('Review required · automation paused'),
          if (g.transaction != null)
            SelectableText('Reference: ${g.transaction}'),
          if (order.paidAt != null) Text('Paid: ${_stamp(order.paidAt!)}'),
          if (g.refundedAt != null) Text('Refunded: ${_stamp(g.refundedAt!)}'),
          if (active || g.firstSent != null)
            Text('First reminder: ${_reminder(g.firstSent, g.firstDue)}'),
          if (order.lastReminderAt != null &&
              order.lastReminderAt != g.firstSent)
            Text('Last reminder: ${_stamp(order.lastReminderAt!)}'),
          if (active && due != null) Text('Next reminder: ${_stamp(due)}'),
          if (order.status == OrderStatus.cancelled)
            Text(
              'Cancelled: ${g.reason == "payment_expired" ? "Payment expired" : g.reason ?? "Reason unavailable"}${g.cancelledAt == null ? "" : " · ${_stamp(g.cancelledAt!)}"}',
            ),
        ],
      ),
    );
  }
}
