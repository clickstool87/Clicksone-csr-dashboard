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
    super.key,
  });

  final List<TeamNotice> notices;
  final ValueChanged<TeamNotice> onOpen;

  @override
  Widget build(BuildContext context) {
    final count = notices.length;
    return PopupMenuButton<TeamNotice>(
      key: const ValueKey('csr-bell'),
      tooltip: 'Notifications',
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 340, maxWidth: 380),
      onSelected: onOpen,
      itemBuilder: (context) => [
        PopupMenuItem<TeamNotice>(
          enabled: false,
          child: Text(
            count == 0 ? 'You are all caught up' : 'Notifications',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: ClicksoneColors.text,
            ),
          ),
        ),
        for (final notice in notices.take(20))
          PopupMenuItem<TeamNotice>(
            key: ValueKey('notice-${notice.id}'),
            value: notice,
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
      ],
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Badge(
          isLabelVisible: count > 0,
          label: Text(count > 99 ? '99+' : '$count'),
          child: const Icon(Icons.notifications_none_rounded, size: 26),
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
