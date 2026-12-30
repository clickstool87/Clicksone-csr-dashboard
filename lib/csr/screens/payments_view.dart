import 'package:flutter/material.dart';
import '../data/csr_models.dart';
import 'csr_widgets.dart';
import 'gateway_summary.dart';

/// Reuses the shell's live order snapshot without opening another listener.
class PaymentsView extends StatefulWidget {
  const PaymentsView({
    super.key,
    required this.orders,
    required this.client,
    required this.onOpen,
    required this.onClose,
  });
  final List<CsrOrder> orders;
  final CsrClient Function(String) client;
  final ValueChanged<CsrOrder> onOpen;
  final VoidCallback onClose;
  @override
  State<PaymentsView> createState() => _PaymentsViewState();
}

class _PaymentsViewState extends State<PaymentsView> {
  String filter = 'All';
  String query = '';
  bool _matches(ServiceOrder o, String value) => switch (value) {
    'All' => true,
    'Legacy' => o.gateway == null,
    'Gateway' => o.gateway != null,
    'Review' => o.gateway?.review == true,
    'Cancelled' => o.status == OrderStatus.cancelled,
    _ =>
      o.status != OrderStatus.cancelled &&
          o.paymentStatus == value.toLowerCase(),
  };
  @override
  Widget build(BuildContext context) {
    final orders = widget.orders.where((c) => c.order.isCustom).where((c) {
      final o = c.order;
      return [
        widget.client(c.userId).name,
        o.id,
        o.number,
        o.serviceTitle,
        o.gateway?.transaction ?? '',
        o.currency,
      ].any((s) => s.toLowerCase().contains(query));
    }).toList();
    final shown = orders.where((c) => _matches(c.order, filter)).toList();
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Custom order payments',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                TextButton.icon(
                  onPressed: widget.onClose,
                  icon: const Icon(Icons.forum_outlined),
                  label: const Text('Inbox'),
                ),
              ],
            ),
            const Text(
              'Custom offers in the latest 300 orders. Times are local.',
            ),
            const SizedBox(height: 14),
            TextField(
              decoration: const InputDecoration(
                filled: true,
                fillColor: Colors.white,
                prefixIcon: Icon(Icons.search),
                hintText: 'Client, order, currency or transaction',
              ),
              onChanged: (s) => setState(() => query = s.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final f in [
                  'All',
                  'Legacy',
                  'Gateway',
                  'Requested',
                  'Verifying',
                  'Review',
                  'Unpaid',
                  'Processing',
                  'Failed',
                  'Paid',
                  'Refunded',
                  'Cancelled',
                ])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(
                      '$f (${orders.where((c) => _matches(c.order, f)).length})',
                    ),
                    selected: filter == f,
                    onSelected: (_) => setState(() => filter = f),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (shown.isEmpty) const EmptyNote('No matching custom orders.'),
            for (final c in shown)
              Card(
                key: ValueKey('gateway-${c.id}'),
                color: Colors.white,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            widget.client(c.userId).name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          StatusChip(c.order.status),
                          TextButton(
                            onPressed: () => widget.onOpen(c),
                            child: const Text('Open client'),
                          ),
                        ],
                      ),
                      Text('${c.order.serviceTitle} · ${c.order.number}'),
                      if (c.order.gateway != null)
                        GatewaySummary(c.order)
                      else ...[
                        const Divider(),
                        Text('Legacy · ${c.order.currency} ${c.order.price}'),
                        Text(
                          'Payment status: ${c.order.paymentStatus ?? "Unconfirmed"}',
                        ),
                        if (c.order.paidAt != null)
                          Text('Paid: ${c.order.paidAt!.toLocal()}'),
                        if (c.order.lastReminderAt != null)
                          Text(
                            'Last reminder: ${c.order.lastReminderAt!.toLocal()}',
                          ),
                        if (c.order.paymentDueAt != null)
                          Text('Due: ${c.order.paymentDueAt!.toLocal()}'),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
