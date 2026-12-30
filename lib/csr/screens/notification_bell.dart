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
    final width = (MediaQuery.sizeOf(context).width - 24).clamp(0.0, 380.0);
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      reservedPadding: const EdgeInsets.all(12),
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomEnd,
        backgroundColor: const WidgetStatePropertyAll(Colors.white),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: ClicksoneColors.border),
          ),
        ),
      ),
      menuChildren: [
        SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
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
                    icon: const Icon(Icons.done_all_rounded, size: 17),
                    label: const Text('Clear All'),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          width: width,
          child: const Divider(height: 1, color: ClicksoneColors.border),
        ),
        if (count == 0)
          SizedBox(
            width: width,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 24, horizontal: 12),
              child: Column(
                children: [
                  Icon(
                    Icons.check_circle_outline_rounded,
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
            style: MenuItemButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              foregroundColor: ClicksoneColors.text,
            ),
            child: SizedBox(
              width: width - 32,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _color(notice).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_icon(notice), size: 18, color: _color(notice)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _category(notice),
                                style: TextStyle(
                                  color: _color(notice),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              timeAgo(notice.at),
                              style: const TextStyle(
                                color: ClicksoneColors.mutedText,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                color: ClicksoneColors.purple,
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox.square(dimension: 7),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          notice.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          notice.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ClicksoneColors.mutedText,
                            fontSize: 12,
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
            backgroundColor: const Color(0xFFD42750),
            textColor: Colors.white,
            isLabelVisible: count > 0,
            label: Text(count > 99 ? '99+' : '$count'),
            child: const Icon(Icons.notifications_none_rounded, size: 26),
          ),
        ),
      ),
    );
  }

  static String _category(TeamNotice notice) {
    if (notice.inquiryId != null) return 'Website inquiry';
    if (notice.payment) return 'Payment';
    if (notice.revision) return 'Revision';
    if (notice.completed != null) return 'Delivery';
    if (notice.offer != null) return 'Custom offer';
    return 'Message';
  }

  static IconData _icon(TeamNotice notice) => switch (notice.offer?.status) {
    _ when notice.inquiryId != null => Icons.language_rounded,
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
