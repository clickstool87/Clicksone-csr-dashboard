import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

/// A white rounded panel.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: Color(0xFFEDE8F8)),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: status.color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      status.label,
      style: TextStyle(
        color: status.color,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

/// The order's status, as a menu the CSR can change it from.
class StatusMenu extends StatelessWidget {
  const StatusMenu({required this.order, required this.onChanged, super.key});

  final CsrOrder order;
  final ValueChanged<OrderStatus> onChanged;

  /// An order awaiting payment starts with "Mark as paid", so here it can
  /// only be cancelled; other orders never go back to awaiting payment. A
  /// custom offer's order that is completed or cancelled stays that way.
  List<OrderStatus> get _choices => order.order.awaitsPayment
      ? const [OrderStatus.awaitingPayment, OrderStatus.cancelled]
      : order.order.isCustom && order.order.isFinished
      ? [order.order.status]
      : [
          for (final status in OrderStatus.values)
            if (status != OrderStatus.awaitingPayment) status,
        ];

  @override
  Widget build(BuildContext context) => PopupMenuButton<OrderStatus>(
    key: ValueKey('status-${order.id}'),
    tooltip: 'Change status',
    onSelected: (status) {
      if (status != order.order.status) onChanged(status);
    },
    itemBuilder: (context) => [
      for (final status in _choices)
        PopupMenuItem(
          value: status,
          child: Row(
            children: [
              Icon(Icons.circle, size: 10, color: status.color),
              const SizedBox(width: 10),
              Expanded(child: Text(status.label)),
              if (status == order.order.status)
                const Icon(Icons.check, size: 18),
            ],
          ),
        ),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusChip(order.order.status),
        const Icon(
          Icons.expand_more,
          size: 18,
          color: ClicksoneColors.mutedText,
        ),
      ],
    ),
  );
}

class Avatar extends StatelessWidget {
  const Avatar(this.client, {this.size = 40, super.key});

  final CsrClient client;
  final double size;

  static const _colors = [
    Color(0xFF6732FF),
    Color(0xFFFF8A2B),
    Color(0xFF2F9BFF),
    Color(0xFF37B980),
    Color(0xFFE0457B),
  ];

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: size / 2,
    backgroundColor: _colors[client.uid.hashCode.abs() % _colors.length],
    child: Text(
      client.initials,
      style: TextStyle(
        color: Colors.white,
        fontSize: size * 0.36,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.trailing, super.key});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28),
    child: Center(
      child: Text(
        text,
        style: const TextStyle(color: ClicksoneColors.mutedText),
      ),
    ),
  );
}

/// A service's specialist picture (rounded square, face at the top), or
/// its first letter when there is no picture.
class ServiceThumb extends StatelessWidget {
  const ServiceThumb({
    required this.serviceId,
    required this.label,
    this.size = 40,
    this.color,
    super.key,
  });

  final String serviceId;

  /// Used for the letter when there is no picture.
  final String label;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final image = serviceImage(serviceId);
    final tint = color ?? ClicksoneColors.purple;
    final radius = BorderRadius.circular(size * 0.28);
    if (image == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.14),
          borderRadius: radius,
        ),
        alignment: Alignment.center,
        child: Text(
          label.isEmpty ? '?' : label[0],
          style: TextStyle(
            color: tint,
            fontSize: size * 0.42,
            fontWeight: FontWeight.w900,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: tint.withValues(alpha: 0.55), width: 1.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.28 - 1.5),
        child: Image.asset(
          image,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) =>
              ColoredBox(color: tint.withValues(alpha: 0.14)),
        ),
      ),
    );
  }
}
