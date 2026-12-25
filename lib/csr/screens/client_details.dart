import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import '../data/payment_policy.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';
import 'order_revisions.dart';

/// The open client's details on the right: their orders with Clicksone,
/// who they are, and the services they have running now.
class ClientDetails extends StatelessWidget {
  const ClientDetails({
    required this.client,
    required this.data,
    required this.onSetStatus,
    required this.onMarkPaid,
    required this.onDeliver,
    required this.onRemind,
    required this.onCancelExpired,
    required this.paymentExpiry,
    required this.revisions,
    this.onClose,
    super.key,
  });

  final CsrClient client;
  final CsrData data;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<CsrOrder> onMarkPaid;
  final ValueChanged<CsrOrder> onDeliver;
  final ValueChanged<CsrOrder> onRemind;
  final ValueChanged<CsrOrder> onCancelExpired;
  final PaymentExpiry paymentExpiry;
  final Stream<List<OrderRevision>> Function(String orderId) revisions;

  /// When the details are shown on demand: hides them again.
  final VoidCallback? onClose;

  static const _active = {
    OrderStatus.awaitingPayment,
    OrderStatus.pending,
    OrderStatus.inProgress,
    OrderStatus.delivered,
  };

  @override
  Widget build(BuildContext context) {
    final orders = [
      for (final order in data.orders)
        if (order.userId == client.uid) order,
    ];
    // Accepted offers make an order with the offer's id; only those from
    // before that have none.
    final acceptedOffers = [
      for (final offer in data.offers)
        if (offer.userId == client.uid &&
            offer.status == OfferStatus.accepted &&
            data.order(offer.id) == null)
          offer,
    ];
    final active = <_Active>[
      for (final order in orders)
        if (_active.contains(order.order.status))
          _Active(
            serviceId: order.order.serviceId,
            title: order.order.serviceTitle,
            note: order.order.status.label,
            color: order.order.status.color,
          ),
      for (final offer in acceptedOffers)
        _Active(
          serviceId: offer.serviceId,
          title: offer.serviceTitle,
          note: 'Custom offer',
          color: OfferStatus.accepted.color,
        ),
    ];
    return ColoredBox(
      color: Colors.white,
      child: ListView(
        key: const ValueKey('client-details'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F4FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Avatar(client, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        client.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${orders.length} ${orders.length == 1 ? 'order' : 'orders'}'
                        ' · ${active.length} active',
                        style: const TextStyle(
                          color: ClicksoneColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onClose != null)
                  IconButton(
                    tooltip: 'Hide details',
                    visualDensity: VisualDensity.compact,
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const _Heading('Orders with us'),
          if (orders.isEmpty && acceptedOffers.isEmpty)
            const _Muted('This client has no orders with us yet.')
          else ...[
            for (final order in orders)
              _OrderTile(
                order: order,
                onSetStatus: onSetStatus,
                onMarkPaid: onMarkPaid,
                onDeliver: onDeliver,
                onRemind: onRemind,
                onCancelExpired: onCancelExpired,
                paymentExpiry: paymentExpiry,
                revisions: revisions,
              ),
            for (final offer in acceptedOffers) _OfferTile(offer: offer),
          ],
          const _Line(),
          const _Heading('About'),
          _Fact(label: 'Name', value: client.name),
          if (client.email.isNotEmpty)
            _Fact(label: 'Email', value: client.email),
          _Fact(
            label: 'On Clicksone since',
            value: client.joinedAt == null
                ? 'Not known'
                : _monthYear(client.joinedAt!),
          ),
          _Fact(
            label: 'From',
            value: client.location.isEmpty ? 'Not shared' : client.location,
          ),
          const _Line(),
          const _Heading('Active services'),
          if (active.isEmpty)
            const _Muted('No services running right now.')
          else
            for (final (i, item) in active.indexed)
              Padding(
                key: ValueKey('active-$i-${item.serviceId}'),
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    ServiceThumb(
                      serviceId: item.serviceId,
                      label: item.title,
                      size: 38,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Text(
                      item.note,
                      style: TextStyle(
                        color: item.color,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static String _monthYear(DateTime at) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = at.toLocal();
    return '${months[local.month - 1]} ${local.year}';
  }
}

class _Active {
  const _Active({
    required this.serviceId,
    required this.title,
    required this.note,
    required this.color,
  });

  final String serviceId;
  final String title;
  final String note;
  final Color color;
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 24, color: Color(0xFFEDE8F8));
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(color: ClicksoneColors.mutedText, fontSize: 13),
  );
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(
              color: ClicksoneColors.mutedText,
              fontSize: 12.5,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({
    required this.order,
    required this.onSetStatus,
    required this.onMarkPaid,
    required this.onDeliver,
    required this.onRemind,
    required this.onCancelExpired,
    required this.paymentExpiry,
    required this.revisions,
  });

  final CsrOrder order;
  final void Function(CsrOrder order, OrderStatus status) onSetStatus;
  final ValueChanged<CsrOrder> onMarkPaid;
  final ValueChanged<CsrOrder> onDeliver;
  final ValueChanged<CsrOrder> onRemind;
  final ValueChanged<CsrOrder> onCancelExpired;
  final PaymentExpiry paymentExpiry;
  final Stream<List<OrderRevision>> Function(String orderId) revisions;

  static const _small = TextStyle(
    color: ClicksoneColors.mutedText,
    fontSize: 12,
  );

  /// Where a paid custom offer's order stands with its revisions.
  String get _progress {
    final o = order.order;
    final used = o.revisionsAllowed == 0
        ? 'No revisions included'
        : '${o.revisionsUsed} of ${o.revisionsAllowed} revisions used';
    return switch (o.status) {
      OrderStatus.inProgress when o.revisionRequested =>
        'Revision ${o.revisionsUsed} of ${o.revisionsAllowed} requested',
      OrderStatus.delivered => 'Waiting for the client to review. $used.',
      OrderStatus.completed =>
        o.completedAt == null
            ? 'Completed. $used.'
            : 'Completed ${formatOrderDate(o.completedAt!)}. $used.',
      _ => 'Paid. $used.',
    };
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFFAF8FF),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFEDE8F8)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ServiceThumb(
              serviceId: order.order.serviceId,
              label: order.order.serviceTitle,
              size: 36,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.order.serviceTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    '${order.order.number} · \$${order.order.price}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: ClicksoneColors.mutedText,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            StatusMenu(
              order: order,
              onChanged: (status) => onSetStatus(order, status),
            ),
          ],
        ),
        if (order.order.awaitsPayment) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.order.paymentRequested
                      ? 'The client asked for payment details.'
                      : 'Not paid yet. Do not start work.',
                  style: const TextStyle(
                    color: ClicksoneColors.mutedText,
                    fontSize: 12,
                  ),
                ),
              ),
              FilledButton(
                key: ValueKey('mark-paid-${order.id}'),
                onPressed: () => onMarkPaid(order),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text(
                  'Mark as paid',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  order.order.lastReminderAt == null
                      ? 'No reminder sent yet.'
                      : 'Last reminder: '
                            '${timeAgo(order.order.lastReminderAt)}',
                  style: _small,
                ),
              ),
              if (paymentExpiry.isExpired(order.order))
                TextButton(
                  key: ValueKey('cancel-expired-${order.id}'),
                  onPressed: () => onCancelExpired(order),
                  child: const Text(
                    'Cancel expired order',
                    style: TextStyle(fontSize: 12),
                  ),
                )
              else
                TextButton(
                  key: ValueKey('remind-${order.id}'),
                  onPressed: canRemind(order.order)
                      ? () => onRemind(order)
                      : null,
                  child: const Text(
                    'Send reminder',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
        ],
        if (order.order.isCustom && order.order.isPaid) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text(_progress, style: _small)),
              if (order.order.status == OrderStatus.inProgress)
                FilledButton(
                  key: ValueKey('deliver-${order.id}'),
                  onPressed: () => onDeliver(order),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Text(
                    order.order.revisionRequested ? 'Deliver again' : 'Deliver',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
            ],
          ),
          if (order.order.revisionsUsed > 0)
            OrderRevisions(
              key: ValueKey('revisions-${order.id}'),
              order: order,
              revisions: revisions,
            ),
        ],
      ],
    ),
  );
}

class _OfferTile extends StatelessWidget {
  const _OfferTile({required this.offer});

  final ChatOffer offer;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('accepted-offer-${offer.id}'),
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFF2FBF6),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFCDEBDB)),
    ),
    child: Row(
      children: [
        ServiceThumb(
          serviceId: offer.serviceId,
          label: offer.serviceTitle,
          size: 36,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                offer.serviceTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              Text(
                'Custom offer · ${offer.priceLabel}',
                style: const TextStyle(
                  color: ClicksoneColors.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Text(
          OfferStatus.accepted.label,
          style: TextStyle(
            color: OfferStatus.accepted.color,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}
