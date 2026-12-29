import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';

/// The bell in the top bar: unread client messages, answered offers, and
/// orders with a payment, revision or acceptance to look at. Picking one
/// opens that client's chat.
class NotificationBell extends StatelessWidget {
  const NotificationBell({
    required this.notices,
    required this.onOpen,
    required this.onClear,
    super.key,
  });

  final List<TeamNotice> notices;
  final ValueChanged<TeamNotice> onOpen;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final count = notices.length;
    final width = (MediaQuery.sizeOf(context).width - 24).clamp(0.0, 360.0);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      reservedPadding: const EdgeInsets.all(12),
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: ClicksoneColors.border),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Notifications',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: ClicksoneColors.text,
                    ),
                  ),
                ),
                if (count > 0)
                  TextButton.icon(
                    key: const ValueKey('csr-clear-notices'),
                    onPressed: onClear,
                    style: TextButton.styleFrom(
                      foregroundColor: ClicksoneColors.purple,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Clear All'),
                  ),
              ],
            ),
          ),
        ),
        if (count == 0)
          SizedBox(
            width: width,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    color: ClicksoneColors.purple,
                    size: 26,
                  ),
                  SizedBox(height: 8),
                  Text(
                    "You're all caught up!",
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        for (final notice in notices.take(20))
          MenuItemButton(
            key: ValueKey('notice-${notice.id}'),
            onPressed: () => onOpen(notice),
            child: SizedBox(
              width: width - 32,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _color(notice).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_icon(notice), size: 18, color: _color(notice)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notice.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          notice.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ClicksoneColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          timeAgo(notice.at),
                          style: const TextStyle(
                            color: ClicksoneColors.mutedText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => IconButton(
        key: const ValueKey('csr-bell'),
        tooltip: 'Notifications',
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: Padding(
          padding: const EdgeInsets.all(8),
          child: Badge(
            isLabelVisible: count > 0,
            label: Text(count > 99 ? '99+' : '$count'),
            child: const Icon(Icons.notifications_none_rounded, size: 26),
          ),
        ),
      ),
    );
  }

  static IconData _icon(TeamNotice notice) => switch (notice.offer?.status) {
    _ when notice.payment => Icons.credit_card_outlined,
    _ when notice.revision => Icons.edit_note_outlined,
    _ when notice.completed != null => OrderStatus.completed.icon,
    OfferStatus.accepted => Icons.check_circle_outline,
    OfferStatus.declined => Icons.cancel_outlined,
    _ => Icons.chat_bubble_outline,
  };

  static Color _color(TeamNotice notice) => switch (notice.offer?.status) {
    _ when notice.payment => OrderStatus.awaitingPayment.color,
    _ when notice.revision => OrderStatus.inProgress.color,
    _ when notice.completed != null => OrderStatus.completed.color,
    OfferStatus.accepted => OfferStatus.accepted.color,
    OfferStatus.declined => OfferStatus.declined.color,
    _ => ClicksoneColors.purple,
  };
}
