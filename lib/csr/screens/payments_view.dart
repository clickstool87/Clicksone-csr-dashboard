import 'package:flutter/material.dart';
import '../data/csr_models.dart';
import '../../app/theme.dart';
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
  final search = TextEditingController();
  String filter = 'All', method = 'All methods';
  bool newest = true;
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String status(ServiceOrder o) {
    if (o.status == OrderStatus.cancelled) return 'Cancelled';
    return switch (o.paymentStatus) {
      'paid' => 'Paid',
      'unpaid' => 'Unpaid',
      'failed' => 'Failed',
      'requested' => 'Requested',
      'processing' => 'Processing',
      'verifying' => 'Verifying',
      'refunded' => 'Refunded',
      _ => 'Unconfirmed',
    };
  }

  bool matches(ServiceOrder o, String key) => switch (key) {
    'All' => true,
    'Review' => o.gateway?.review == true,
    'Pending' => const [
      'Unpaid',
      'Requested',
      'Verifying',
      'Processing',
    ].contains(status(o)),
    _ => status(o) == key,
  };
  void reset() => setState(() {
    search.clear();
    filter = 'All';
    method = 'All methods';
    newest = true;
  });
  @override
  Widget build(BuildContext context) {
    final query = search.text.trim().toLowerCase();
    final orders = widget.orders.where((c) {
      final o = c.order;
      if (!o.isCustom) return false;
      if (method != 'All methods' &&
          (method == 'Gateway') != (o.gateway != null))
        return false;
      final client = widget.client(c.userId);
      return [
        client.name,
        client.email,
        o.id,
        o.number,
        o.serviceTitle,
        o.gateway?.transaction ?? '',
        o.currency,
        o.price.toString(),
      ].any((s) => s.toLowerCase().contains(query));
    }).toList();
    final shown = orders.where((c) => matches(c.order, filter)).toList()
      ..sort(
        (a, b) => newest
            ? b.order.createdAt.compareTo(a.order.createdAt)
            : a.order.createdAt.compareTo(b.order.createdAt),
      );
    final narrow = MediaQuery.sizeOf(context).width < 700;
    final pad = narrow ? 12.0 : 24.0;
    final statuses = [
      'All',
      'Pending',
      'Paid',
      'Review',
      'Unpaid',
      'Requested',
      'Processing',
      'Verifying',
      'Failed',
      'Refunded',
      'Cancelled',
      'Unconfirmed',
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView.builder(
          padding: EdgeInsets.all(pad),
          itemCount: shown.length + 1,
          itemBuilder: (ctx, index) {
            if (index > 0) return _order(shown[index - 1], narrow);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Payments',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: widget.onClose,
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('Inbox'),
                    ),
                  ],
                ),
                const Text(
                  'Custom offers from the latest 300 orders',
                  style: TextStyle(color: Color(0xFF625C72)),
                ),
                const SizedBox(height: 18),
                LayoutBuilder(
                  builder: (_, box) {
                    final cols = box.maxWidth < 650 ? 2 : 4;
                    return Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final (key, icon, tint) in [
                          (
                            'All',
                            Icons.receipt_long_outlined,
                            ClicksoneColors.purple,
                          ),
                          (
                            'Pending',
                            Icons.schedule_rounded,
                            const Color(0xFFAB5700),
                          ),
                          (
                            'Paid',
                            Icons.check_circle_outline_rounded,
                            const Color(0xFF007961),
                          ),
                          (
                            'Review',
                            Icons.flag_outlined,
                            const Color(0xFFB03454),
                          ),
                        ])
                          SizedBox(
                            width: (box.maxWidth - 10 * (cols - 1)) / cols,
                            child: Material(
                              color: filter == key
                                  ? tint.withValues(alpha: 0.07)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                                side: BorderSide(
                                  color: filter == key
                                      ? tint
                                      : ClicksoneColors.border,
                                ),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: ValueKey('filter-$key'),
                                onTap: () => setState(() => filter = key),
                                child: Padding(
                                  padding: EdgeInsets.all(narrow ? 10 : 16),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: tint.withValues(alpha: 0.10),
                                          borderRadius: BorderRadius.circular(
                                            11,
                                          ),
                                        ),
                                        child: Icon(
                                          icon,
                                          size: 20,
                                          color: tint,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              key == 'All' ? 'All orders' : key,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF565065),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '${orders.where((c) => matches(c.order, key)).length}',
                                              style: const TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 18),
                Panel(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        controller: search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: narrow
                              ? 'Search payments'
                              : 'Search by client, order, service, currency or reference',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: search.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(search.clear),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 12,
                              children: [
                                _select(
                                  filter,
                                  statuses,
                                  (s) => setState(() => filter = s),
                                  'All statuses',
                                ),
                                _select(
                                  method,
                                  ['All methods', 'Gateway', 'Legacy'],
                                  (s) => setState(() => method = s),
                                  'All methods',
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: newest
                                ? 'Show oldest first'
                                : 'Show newest first',
                            onPressed: () => setState(() => newest = !newest),
                            icon: Icon(
                              newest
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${shown.length} ${shown.length == 1 ? "order" : "orders"} · ${newest ? "Newest" : "Oldest"} first',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF615975),
                          ),
                        ),
                      ),
                      if (query.isNotEmpty ||
                          filter != 'All' ||
                          method != 'All methods' ||
                          !newest)
                        TextButton(
                          onPressed: reset,
                          child: const Text('Reset filters'),
                        ),
                    ],
                  ),
                ),
                if (shown.isEmpty)
                  const Panel(
                    child: Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: 32),
                        child: Text('No matching custom orders.'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _select(
    String current,
    List<String> values,
    ValueChanged<String> onSelect,
    String label,
  ) => PopupMenuButton<String>(
    tooltip: label,
    onSelected: onSelect,
    itemBuilder: (_) => [
      for (final v in values)
        CheckedPopupMenuItem(
          value: v,
          checked: v == current,
          child: Text(v == 'All' ? label : v),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            current == 'All' ? label : current,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const Icon(Icons.expand_more, size: 18),
        ],
      ),
    ),
  );

  Widget _order(CsrOrder c, bool narrow) {
    final o = c.order;
    final client = widget.client(c.userId);
    final state = status(o);
    final tint = switch (state) {
      'Paid' => const Color(0xFF007961),
      'Failed' || 'Cancelled' => const Color(0xFFB03454),
      'Unpaid' || 'Requested' => const Color(0xFFA05300),
      _ => ClicksoneColors.purple,
    };
    final amount = Column(
      crossAxisAlignment: narrow
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.end,
      children: [
        Text(
          '${o.currency} ${o.price}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            state,
            style: TextStyle(
              color: tint,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
    return Padding(
      key: ValueKey('payment-${o.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(client, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${o.serviceTitle} · ${o.number}',
                        style: const TextStyle(
                          color: Color(0xFF5C546B),
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        formatOrderDate(o.createdAt.toLocal()),
                        style: const TextStyle(
                          color: Color(0xFF756C84),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!narrow) amount,
              ],
            ),
            if (narrow) ...[const SizedBox(height: 10), amount],
            const Divider(height: 24, color: ClicksoneColors.border),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusChip(o.status),
                Text(
                  o.gateway == null ? 'Legacy' : 'Bank gateway',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (o.gateway?.review == true)
                  const Text(
                    'Review required',
                    style: TextStyle(
                      color: Color(0xFFB03454),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => widget.onOpen(c),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open client'),
                ),
              ],
            ),
            Theme(
              data: Theme.of(
                context,
              ).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: ValueKey('details-${c.id}'),
                tilePadding: EdgeInsets.zero,
                dense: true,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: const Text(
                  'Payment details',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                children: [
                  SelectableText('Order ID: ${o.id}'),
                  if (o.gateway != null)
                    GatewaySummary(o)
                  else ...[
                    if (o.paymentRequestedAt != null)
                      Text(
                        'Requested: ${formatOrderDate(o.paymentRequestedAt!.toLocal())}',
                      ),
                    if (o.paidAt != null)
                      Text('Paid: ${formatOrderDate(o.paidAt!.toLocal())}'),
                    if (o.lastReminderAt != null)
                      Text(
                        'Last reminder: ${formatOrderDate(o.lastReminderAt!.toLocal())}',
                      ),
                    if (o.paymentDueAt != null)
                      Text(
                        'Due: ${formatOrderDate(o.paymentDueAt!.toLocal())}',
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
