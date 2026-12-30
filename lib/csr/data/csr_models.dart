import 'package:flutter/painting.dart' show Color;
import '../../features/messages/models/conversation.dart'
    show MessageAttachment;
import '../../features/messages/data/message_reactions.dart';
import '../../features/messages/models/chat_offer.dart';
import '../../features/orders/models/service_order.dart';

export '../../features/messages/models/conversation.dart'
    show MessageAttachment;
export '../../features/messages/models/chat_offer.dart';

export '../../features/orders/models/order_revision.dart' show OrderRevision;
export '../../features/orders/models/service_order.dart'
    show OrderStatus, ServiceOrder, dateFrom, formatOrderDate;

/// A signed-in Clicksone team member (a CSR or an admin).
class CsrMember {
  const CsrMember({
    required this.uid,
    required this.email,
    required this.name,
    this.role = 'csr',
  });

  final String uid;
  final String email;
  final String name;

  /// `csr` or `admin`, from the member's `team/{uid}` document.
  final String role;
}

/// A customer of the app, from `users/{uid}`.
class CsrClient {
  const CsrClient({
    required this.uid,
    required this.name,
    this.email = '',
    this.joinedAt,
    this.location = '',
  });

  final String uid;
  final String name;
  final String email;

  /// When the client first signed in to the app.
  final DateTime? joinedAt;

  /// Where the client is, from their profile (may be empty).
  final String location;

  /// Shown when the client has not saved a profile yet.
  factory CsrClient.unknown(String uid) => CsrClient(
    uid: uid,
    name: 'Client ${uid.length > 6 ? uid.substring(0, 6) : uid}',
  );

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    final first = parts.first.isEmpty ? '?' : parts.first[0];
    final second = parts.length > 1 && parts[1].isNotEmpty ? parts[1][0] : '';
    return (first + second).toUpperCase();
  }
}

/// An order with the client it belongs to.
class CsrOrder {
  const CsrOrder({required this.order, required this.userId});

  final ServiceOrder order;
  final String userId;

  String get id => order.id;
}

/// A chat's title. Chats made before the team was renamed still have the old
/// default title saved; any other title is shown as it is.
String chatTitle(String saved) =>
    saved == 'Clicks Team' ? 'ClicksOne Team' : saved;

/// One client chat, from `conversations/{id}`.
class CsrConversation {
  const CsrConversation({
    required this.id,
    required this.userId,
    required this.title,
    required this.lastMessage,
    this.orderId = '',
    this.lastMessageAt,
    this.unreadForTeam = 0,
    this.lastFromTeam = false,
    this.customerTypingAt,
  });

  factory CsrConversation.fromMap(String id, Map<String, dynamic> data) =>
      CsrConversation(
        id: id,
        userId: data['userId'] as String? ?? '',
        title: chatTitle(data['title'] as String? ?? 'Chat'),
        lastMessage: data['lastMessage'] as String? ?? '',
        orderId: data['orderId'] as String? ?? '',
        lastMessageAt: dateFrom(data['lastMessageAt']),
        unreadForTeam: (data['unreadForTeam'] as num?)?.toInt() ?? 0,
        lastFromTeam: data['lastSenderRole'] == 'team',
        customerTypingAt: dateFrom(data['customerTypingAt']),
      );

  final String id;
  final String userId;
  final String title;
  final String lastMessage;
  final String orderId;
  final DateTime? lastMessageAt;
  final int unreadForTeam;
  final bool lastFromTeam;
  final DateTime? customerTypingAt;

  bool get needsReply =>
      !lastFromTeam && (lastMessage.trim().isNotEmpty || unreadForTeam > 0);

  /// The client typed in the last few seconds and has not sent it yet: a
  /// message newer than the typing signal means they are done.
  bool get clientTyping {
    final at = customerTypingAt;
    if (at == null) return false;
    final sent = lastMessageAt;
    if (sent != null && !at.isAfter(sent)) return false;
    // Allows a little clock difference between this computer and the server.
    final age = DateTime.now().difference(at);
    return age < const Duration(seconds: 6) &&
        age > const Duration(seconds: -30);
  }
}

/// One chat message.
class CsrMessage {
  const CsrMessage({
    required this.id,
    required this.text,
    required this.fromTeam,
    required this.at,
    this.senderId = '',
    this.replyTo,
    this.system = false,
    this.edited = false,
    this.deleted = false,
    this.attachment,
    this.reactions = const {},
    this.offerId,
  });

  factory CsrMessage.fromMap(String id, Map<String, dynamic> data) =>
      CsrMessage(
        id: id,
        text: data['text'] as String? ?? '',
        senderId: data['senderId'] as String? ?? '',
        replyTo: data['replyTo'] is String ? data['replyTo'] as String : null,
        system: data.containsKey('system') || data.containsKey('type'),
        edited: data['editedAt'] != null,
        deleted: data['deletedAt'] != null,
        fromTeam: data['senderRole'] == 'team',
        at: dateFrom(data['createdAt']) ?? DateTime.now(),
        attachment: MessageAttachment.fromMap(data['attachment']),
        reactions: reactionsFrom(data['reactions']),
        offerId: data['offerId'] as String?,
      );

  final String id;
  final String text;
  final bool fromTeam;
  final String senderId;
  final String? replyTo;
  final bool system;
  final bool edited;
  final bool deleted;

  bool canChange(String uid, {DateTime? now}) {
    final age = (now ?? DateTime.now()).difference(at);
    return fromTeam &&
        uid.isNotEmpty &&
        uid == senderId &&
        !deleted &&
        offerId == null &&
        !age.isNegative &&
        age < const Duration(minutes: 15);
  }

  final DateTime at;

  /// A photo or file sent in this message.
  final MessageAttachment? attachment;

  /// Emoji reactions by user id: the client's and each team member's.
  final Map<String, String> reactions;

  /// A custom offer this message carries (`offers/{offerId}`).
  final String? offerId;

  /// The text to show: none when it only names the attachment.
  String get visibleText =>
      attachment != null && text == attachment!.fallbackText ? '' : text;
}

/// "Just now", "5 min", "3 h", "2 d" or the date.
String timeAgo(DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final gap = (now ?? DateTime.now()).difference(at);
  if (gap.inMinutes < 1) return 'Just now';
  if (gap.inHours < 1) return '${gap.inMinutes} min';
  if (gap.inDays < 1) return '${gap.inHours} h';
  if (gap.inDays < 7) return '${gap.inDays} d';
  return formatOrderDate(at).split(',').first;
}

/// Someone on the dashboard's Team page: a CSR or admin, or an email an
/// admin added who has not signed in yet ([invited]).
class TeamEntry {
  const TeamEntry({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.active,
    this.invited = false,
  });

  /// The person's UID, or the email for an invite.
  final String id;
  final String email;
  final String name;

  /// `csr` or `admin`.
  final String role;
  final bool active;

  /// Added by an admin, waiting for the person's first sign-in.
  final bool invited;

  bool get isAdmin => role == 'admin';
}

/// One of Clicksone's services, for Create an offer.
class CsrService {
  const CsrService({
    required this.id,
    required this.title,
    this.specialistName = '',
    this.color,
  });

  final String id;
  final String title;
  final String specialistName;

  /// The service's accent colour, when known.
  final Color? color;
}

/// The specialist's picture for each service (from the app).
const _serviceImages = {
  'branding-identity': 'icon',
  'ui-ux-design': 'nexa',
  'website-design': 'aksel',
  'presentation-design': 'lyra',
  'print-publication': 'victor',
  'motion-graphics': 'ziva',
  'video-multimedia': 'jinpark',
  'graphic-design': 'nero',
  'illustration-art': 'blaze',
  'social-media-design': 'knox',
  'advertising-marketing': 'nova',
  'ecommerce-design': 'zora',
  'email-newsletter': 'jacks',
  'fashion-apparel': 'goldie',
};

/// The picture for a service id, e.g. `assets/characters/lyra.jpg`.
String? serviceImage(String serviceId) {
  final name = _serviceImages[serviceId];
  return name == null ? null : 'assets/characters/$name.jpg';
}

/// A saved answer the team can drop into a reply.
class QuickReply {
  const QuickReply({required this.id, required this.text});

  final String id;
  final String text;
}

/// Answers the team starts with until they save their own.
const defaultQuickReplies = [
  'Hi! Thanks for reaching out. How can we help you today?',
  'Thank you! We have received your files and will get started right away.',
  'Your order is in progress. We will share the first draft soon.',
  'Could you share a few more details or examples of what you like?',
  'Your delivery is ready. Please review it and let us know if you need any changes.',
];

/// Something for the team's bell: a client wrote, answered an offer, wants to
/// pay, asked for a revision or accepted a delivery.
class TeamNotice {
  const TeamNotice({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.at,
    this.conversationId,
    this.offer,
    this.payment = false,
    this.revision = false,
    this.completed,
    this.sourceAt,
    this.inquiryId,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final DateTime at;
  final String? conversationId;

  /// Stable event time when the display time requires a legacy fallback.
  final DateTime? sourceAt;

  DateTime get eventAt => sourceAt ?? at;

  /// The answered offer, when this notice is about one.
  final ChatOffer? offer;

  /// The client asked for payment details; stays until the order is paid or
  /// cancelled.
  final bool payment;

  /// The client asked for changes; stays until the order is delivered again.
  final bool revision;

  /// The order the client just completed by accepting its delivery.
  final CsrOrder? completed;
  final String? inquiryId;
}
