import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../features/messages/data/chat_attachments.dart';
import '../../features/orders/models/order_revision.dart' show watchRevisions;
import 'csr_models.dart';
import 'dashboard_url.dart';
import 'payment_policy.dart';

/// Everything the CSR dashboard reads and changes. The live version works on
/// the same Firestore data as the app, so a change here shows in the
/// client's app at once.
abstract class CsrRepository {
  Stream<List<CsrOrder>> orders();
  Stream<List<CsrConversation>> conversations();
  Stream<List<CsrMessage>> messages(String conversationId);
  Stream<Map<String, CsrClient>> clients();

  /// Moves an order along and tells the client in their app. Throws an
  /// [OrderChangedException] when the order has changed in the meantime.
  Future<void> setStatus(CsrOrder order, OrderStatus status);

  /// The client's payment for a custom offer's order has arrived: the order
  /// starts and the client is told. Throws an [OrderChangedException] when
  /// the order no longer awaits payment (e.g. the client just cancelled it).
  Future<void> markPaid(CsrOrder order);

  /// Reminds the client to pay, at most once every [reminderGap].
  Future<void> remindPayment(CsrOrder order);

  /// How long clients have to pay; off unless the build turns it on.
  PaymentExpiry get paymentExpiry;

  /// Cancels an order that was not paid in time (see [paymentExpiry]).
  Future<void> cancelExpired(CsrOrder order);

  /// What the client asked to change on an order, newest first.
  Stream<List<OrderRevision>> revisions(String orderId);

  /// The team has seen that the client accepted a delivery (clears the bell).
  Future<void> markCompletionSeen(CsrOrder order);

  /// Replies in a chat as "ClicksOne Team" and tells the client.
  Future<void> reply(CsrConversation conversation, String text);

  /// A null replacement removes the message from the chat.
  Future<void> changeMessage(
    String chatId,
    CsrMessage original,
    String? replacement,
  );

  /// Sends a photo or file in a chat as "ClicksOne Team" and tells the client.
  /// Try again with the same [upload] to continue an interrupted one.
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
    AttachmentUpload? upload,
  });

  /// The bytes of a photo or file in a chat.
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  );

  /// The signed-in team member's id, for their own reactions.
  String get memberId;

  /// Sets this team member's reaction on a message; null removes it.
  Future<void> react(String conversationId, String messageId, String? emoji);

  /// The team has read the chat.
  Future<void> markRead(String conversationId);

  /// Clicksone's services, for Create an offer.
  Stream<List<CsrService>> services();

  /// Every custom offer, newest first.
  Stream<List<ChatOffer>> offers();

  /// Sends a custom offer in a chat as "ClicksOne Team" and tells the client.
  Future<void> sendOffer(CsrConversation conversation, OfferDraft draft);

  /// Takes back an offer the client has not answered yet.
  Future<void> withdrawOffer(ChatOffer offer);

  /// The team has seen the client's answer to an offer (clears the bell).
  Future<void> markOfferSeen(ChatOffer offer);

  /// The team's saved quick replies.
  Stream<List<QuickReply>> quickReplies();
  Future<void> addQuickReply(String text);
  Future<void> removeQuickReply(QuickReply reply);

  /// Shows "Typing..." in the client's app for a few seconds.
  Future<void> typing(String conversationId);

  /// Everyone with dashboard access. Admins also see switched-off people and
  /// invited emails; CSRs see only who is active now ([activeOnly]).
  Stream<List<TeamEntry>> team({bool activeOnly = false});

  /// Admins: gives an email CSR (or admin) access. Someone with a Clicksone
  /// account gets it at once (returns false); anyone else gets an invite
  /// that turns into access when they join (returns true).
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  });

  /// Admins: switches someone's access on or off.
  Future<void> setTeamActive(TeamEntry entry, bool active);

  /// Admins: takes someone off the team (or cancels an invite).
  Future<void> removeTeamMember(TeamEntry entry);

  /// Admins: emails an invited person a link that signs them in to the
  /// dashboard and turns their invite into access.
  Future<InviteEmail> sendInviteEmail(String email);
}

/// What happened to an invite email.
enum InviteEmail {
  sent,

  /// Email-link sign-in is switched off in Firebase Authentication.
  notEnabled,
  failed,
}

/// Turns an email into the ID used for invites.
String inviteId(String email) => email.trim().toLowerCase();

class FirestoreCsrRepository implements CsrRepository {
  FirestoreCsrRepository(
    this.db,
    this.member, {
    this.auth,
    this.paymentExpiry = const PaymentExpiry(),
    this.reminders = const NoReminderSchedule(),
  });

  final FirebaseFirestore db;
  final CsrMember member;

  /// Sends invite emails; null in tests.
  final FirebaseAuth? auth;

  @override
  final PaymentExpiry paymentExpiry;

  /// Automatic payment reminders, once there is a server for them.
  final ReminderSchedule reminders;

  final _lastTyping = <String, DateTime>{};

  @override
  Stream<List<CsrOrder>> orders() => db
      .collection('orders')
      .orderBy('createdAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrOrder(
              order: ServiceOrder.fromMap(doc.id, doc.data()),
              userId: doc.data()['userId'] as String? ?? '',
            ),
        ],
      );

  @override
  Stream<List<CsrConversation>> conversations() => db
      .collection('conversations')
      .orderBy('lastMessageAt', descending: true)
      .limit(300)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrConversation.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<List<CsrMessage>> messages(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .collection('messages')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            CsrMessage.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Stream<Map<String, CsrClient>> clients() => db
      .collection('users')
      .limit(1000)
      .snapshots()
      .map(
        (snapshot) => {
          for (final doc in snapshot.docs)
            doc.id: CsrClient(
              uid: doc.id,
              name: doc.data()['name'] as String? ?? 'Client',
              email: doc.data()['email'] as String? ?? '',
              joinedAt: dateFrom(doc.data()['createdAt']),
              location: doc.data()['location'] as String? ?? '',
            ),
        },
      );

  /// Changes an order and tells the client, in one step on the server's
  /// current copy. [check] sees that copy and throws when the change no
  /// longer fits, so a stale screen cannot undo what someone else just did
  /// or send the client a second notice.
  Future<void> _change(
    CsrOrder order, {
    required void Function(ServiceOrder fresh) check,
    required Map<String, Object?> Function(ServiceOrder fresh) fields,
    required String title,
    required String Function(ServiceOrder fresh) body,
  }) =>
      runOrderTransaction(db, (transaction) async {
        final ref = db.collection('orders').doc(order.id);
        final data = (await transaction.get(ref)).data();
        if (data == null) throw const OrderChangedException();
        final fresh = ServiceOrder.fromMap(order.id, data);
        check(fresh);
        transaction
          ..update(ref, {
            ...fields(fresh),
            'updatedAt': FieldValue.serverTimestamp(),
          })
          ..set(
            db
                .collection('users')
                .doc(order.userId)
                .collection('notifications')
                .doc(),
            {
              'type': 'order',
              'title': title,
              'body': body(fresh),
              'orderId': order.id,
              'conversationId': fresh.conversationId ?? '',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
            },
          );
      });

  @override
  Future<void> setStatus(CsrOrder order, OrderStatus status) async {
    await _change(
      order,
      check: (fresh) {
        if (fresh.status != order.order.status ||
            fresh.status == status ||
            (fresh.awaitsPayment && status != OrderStatus.cancelled) ||
            (fresh.isCustom && fresh.isFinished) ||
            (fresh.isCustom &&
                status == OrderStatus.delivered &&
                !fresh.isPaid)) {
          throw const OrderChangedException();
        }
      },
      fields: (_) => {
        'status': status.value,
        if (status == OrderStatus.delivered)
          'deliveredAt': FieldValue.serverTimestamp(),
        if (status == OrderStatus.completed)
          'completedAt': FieldValue.serverTimestamp(),
      },
      title: 'Order ${status.label.toLowerCase()}',
      body: (fresh) {
        final text =
            'Your ${fresh.serviceTitle} order ${fresh.number} '
            'is now ${status.label}.';
        if (!fresh.isCustom || status != OrderStatus.delivered) return text;
        final left = fresh.revisionsLeft;
        return left == 0
            ? '$text Please review it and accept the delivery.'
            : '$text Please review it: accept the delivery or request a '
                  'revision ($left left).';
      },
    );
    if (status == OrderStatus.cancelled) await reminders.stop(order.id);
  }

  @override
  Future<void> markPaid(CsrOrder order) async {
    await _change(
      order,
      check: (fresh) {
        if (!fresh.awaitsPayment) throw const OrderChangedException();
      },
      fields: (_) => {
        'status': OrderStatus.inProgress.value,
        'paymentStatus': 'paid',
        'paidAt': FieldValue.serverTimestamp(),
        'paymentConfirmedBy': member.uid,
      },
      title: 'Payment received',
      body: (fresh) =>
          'We received ${fresh.formattedPrice} for your '
          '${fresh.serviceTitle} order ${fresh.number}. '
          'The ClicksOne Team is working on it.',
    );
    await reminders.stop(order.id);
  }

  @override
  Future<void> remindPayment(CsrOrder order) async {
    await _change(
      order,
      check: (fresh) {
        if (!fresh.awaitsPayment) throw const OrderChangedException();
        if (!canRemind(fresh)) throw const ReminderTooSoonException();
      },
      fields: (_) => {'lastReminderAt': FieldValue.serverTimestamp()},
      title: 'Payment reminder',
      body: (fresh) =>
          'Your ${fresh.serviceTitle} order ${fresh.number} is waiting for '
          'your payment of ${fresh.formattedPrice}. Work starts once it is '
          'paid.',
    );
    await reminders.reminded(order.order);
  }

  @override
  Future<void> cancelExpired(CsrOrder order) async {
    await _change(
      order,
      check: (fresh) {
        if (!paymentExpiry.isExpired(fresh)) {
          throw const OrderChangedException();
        }
      },
      fields: (_) => {'status': OrderStatus.cancelled.value},
      title: 'Order cancelled',
      body: (fresh) =>
          'Your ${fresh.serviceTitle} order ${fresh.number} was cancelled '
          'because it was not paid in time.',
    );
    await reminders.stop(order.id);
  }

  @override
  Stream<List<OrderRevision>> revisions(String orderId) =>
      watchRevisions(db, orderId);

  @override
  Future<void> markCompletionSeen(CsrOrder order) =>
      db.collection('orders').doc(order.id).update({'teamSeen': true});

  @override
  Future<void> reply(CsrConversation conversation, String text) async {
    final body = text.trim();
    if (body.isEmpty) return;
    await _post(conversation, text: body, preview: body);
  }

  @override
  Future<void> changeMessage(
    String chatId,
    CsrMessage original,
    String? replacement,
  ) async {
    final chat = db.collection('conversations').doc(chatId);
    final ref = chat.collection('messages').doc(original.id);
    final body = replacement?.trim() ?? 'Message deleted';
    if (body.isEmpty || body.length > 2000) throw const FormatException();
    await db.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      final summary = (await tx.get(chat)).data();
      if (data == null || summary == null || data['createdAt'] == null) {
        throw StateError('Missing message');
      }
      final fresh = CsrMessage.fromMap(original.id, data);
      if (!fresh.canChange(memberId) ||
          original.text != fresh.text ||
          (replacement != null && fresh.attachment != null)) {
        throw StateError('Message changed or time expired');
      }
      tx.update(ref, {
        'text': body,
        if (replacement == null) ...{
          'deletedAt': FieldValue.serverTimestamp(),
          'attachment': FieldValue.delete(),
          'reactions': FieldValue.delete(),
        } else
          'editedAt': FieldValue.serverTimestamp(),
      });
      if (summary['lastSenderRole'] == 'team' &&
          (summary['lastTeamMessageId'] == original.id ||
              (summary['lastTeamMessageId'] == null &&
                  summary['lastMessageAt'] == data['createdAt']))) {
        tx.update(chat, {'lastMessage': body});
      }
    });
  }

  late final _files = FirestoreAttachmentStore(db);

  @override
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
    AttachmentUpload? upload,
  }) async {
    final (id, parts) = await _files.save(
      conversation.id,
      member.uid,
      bytes,
      upload: upload,
    );
    final attachment = MessageAttachment(
      id: id,
      name: name.length > 120 ? name.substring(name.length - 120) : name,
      mime: mime,
      size: bytes.length,
      parts: parts,
      isImage: isImage,
    );
    await _post(
      conversation,
      text: attachment.fallbackText,
      attachment: attachment,
      preview: isImage ? 'Sent a photo' : 'Sent a file: ${attachment.name}',
      messageId: id,
    ).timeout(const Duration(seconds: 60));
  }

  @override
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  ) => _files.load(conversationId, attachment);

  @override
  String get memberId => member.uid;

  @override
  Future<void> react(String conversationId, String messageId, String? emoji) =>
      db
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .doc(messageId)
          .update({'reactions.${member.uid}': emoji ?? FieldValue.delete()});

  /// Adds a team message, updates the chat and notifies the client.
  Future<void> _post(
    CsrConversation conversation, {
    required String text,
    required String preview,
    MessageAttachment? attachment,
    String? offerId,
    String? messageId,
    String notificationTitle = 'New reply from ClicksOne Team',
  }) async {
    final ref = db.collection('conversations').doc(conversation.id);
    final message = ref.collection('messages').doc(messageId);
    final notification = db
        .collection('users')
        .doc(conversation.userId)
        .collection('notifications')
        .doc();
    final messageData = {
      'senderId': member.uid,
      'senderRole': 'team',
      'text': text,
      'attachment': ?attachment?.toMap(),
      'offerId': ?offerId,
      'createdAt': FieldValue.serverTimestamp(),
    };
    final chatData = {
      'lastMessage': preview,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastSenderRole': 'team',
      'lastTeamMessageId': message.id,
      'unreadForTeam': 0,
      'unreadForUser': FieldValue.increment(1),
      'teamTypingAt': null,
    };
    final notificationData = {
      'type': 'message',
      'title': notificationTitle,
      'body': preview.length > 140 ? '${preview.substring(0, 140)}…' : preview,
      'orderId': conversation.orderId,
      'conversationId': conversation.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    };
    if (messageId != null) {
      // A retry uses the same attachment message, unread count and notification.
      await db.runTransaction((transaction) async {
        if ((await transaction.get(message)).exists) return;
        transaction.set(message, messageData);
        transaction.update(ref, chatData);
        transaction.set(notification, notificationData);
      });
      return;
    }

    final batch = db.batch()
      ..set(message, messageData)
      ..update(ref, chatData)
      ..set(notification, notificationData);
    await batch.commit();
  }

  @override
  Stream<List<CsrService>> services() =>
      db.collection('services').snapshots().map((snapshot) {
        final list = [
          for (final doc in snapshot.docs)
            if (doc.data()['active'] != false)
              (
                order: (doc.data()['sortOrder'] as num?)?.toInt() ?? 999,
                service: CsrService(
                  id: doc.id,
                  title: doc.data()['title'] as String? ?? doc.id,
                  specialistName: doc.data()['specialistName'] as String? ?? '',
                  color: _hexColor(doc.data()['accentColor']),
                ),
              ),
        ]..sort((a, b) => a.order.compareTo(b.order));
        return [for (final item in list) item.service];
      });

  static Color? _hexColor(Object? value) {
    if (value is! String) return null;
    final hex = value.replaceFirst('#', '');
    final parsed = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
    return parsed == null ? null : Color(parsed);
  }

  @override
  Stream<List<ChatOffer>> offers() => db
      .collection('offers')
      .orderBy('createdAt', descending: true)
      .limit(500)
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            ChatOffer.fromMap(doc.id, doc.data()),
        ],
      );

  @override
  Future<void> sendOffer(CsrConversation conversation, OfferDraft draft) async {
    final offerRef = db.collection('offers').doc();
    final expires = draft.expiresInDays == null
        ? null
        : Timestamp.fromDate(
            DateTime.now().add(Duration(days: draft.expiresInDays!)),
          );
    final offer = ChatOffer(
      id: offerRef.id,
      userId: conversation.userId,
      conversationId: conversation.id,
      serviceId: draft.serviceId,
      serviceTitle: draft.serviceTitle,
      description: draft.description,
      price: draft.price,
      deliveryDays: draft.deliveryDays,
      status: OfferStatus.pending,
      createdAt: DateTime.now(),
    );
    await offerRef.set({
      'userId': conversation.userId,
      'conversationId': conversation.id,
      'serviceId': draft.serviceId,
      'serviceTitle': draft.serviceTitle,
      'specialistName': draft.specialistName,
      'description': draft.description,
      'price': draft.price,
      'currency': 'USD',
      'deliveryDays': draft.deliveryDays,
      'revisions': draft.revisions,
      'includes': draft.includes,
      'askRequirements': draft.askRequirements,
      'expiresAt': expires,
      'status': 'pending',
      'teamSeen': true,
      'createdBy': member.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _post(
      conversation,
      text: offer.chatText,
      offerId: offerRef.id,
      preview: 'Sent you a custom offer',
      notificationTitle: 'New custom offer from ClicksOne Team',
    );
  }

  @override
  Future<void> withdrawOffer(ChatOffer offer) =>
      db.collection('offers').doc(offer.id).update({
        'status': 'withdrawn',
        'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> markOfferSeen(ChatOffer offer) =>
      db.collection('offers').doc(offer.id).update({'teamSeen': true});

  @override
  Stream<List<QuickReply>> quickReplies() => db
      .collection('teamQuickReplies')
      .orderBy('createdAt')
      .snapshots()
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            QuickReply(id: doc.id, text: doc.data()['text'] as String? ?? ''),
        ],
      );

  @override
  Future<void> addQuickReply(String text) =>
      db.collection('teamQuickReplies').add({
        'text': text.trim(),
        'createdBy': member.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> removeQuickReply(QuickReply reply) =>
      db.collection('teamQuickReplies').doc(reply.id).delete();

  @override
  Future<void> markRead(String conversationId) => db
      .collection('conversations')
      .doc(conversationId)
      .update({'unreadForTeam': 0});

  @override
  Future<void> typing(String conversationId) async {
    // At most every 3 seconds; the app shows "Typing..." for 6.
    final last = _lastTyping[conversationId];
    if (last != null && DateTime.now().difference(last).inSeconds < 3) return;
    _lastTyping[conversationId] = DateTime.now();
    try {
      await db.collection('conversations').doc(conversationId).update({
        'teamTypingAt': FieldValue.serverTimestamp(),
      });
    } on Exception {
      // Typing is only a nicety.
    }
  }

  @override
  Stream<List<TeamEntry>> team({bool activeOnly = false}) {
    final controller = StreamController<List<TeamEntry>>();
    var members = <TeamEntry>[];
    var invites = <TeamEntry>[];
    void emit() {
      final all = [...members, ...invites]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      controller.add(all);
    }

    final subscriptions = [
      (activeOnly
              ? db.collection('team').where('active', isEqualTo: true)
              : db.collection('team'))
          .snapshots()
          .listen((snapshot) {
            members = [
              for (final doc in snapshot.docs)
                TeamEntry(
                  id: doc.id,
                  email: doc.data()['email'] as String? ?? '',
                  name: doc.data()['name'] as String? ?? 'Team member',
                  role: doc.data()['role'] as String? ?? 'csr',
                  active: doc.data()['active'] as bool? ?? true,
                ),
            ];
            emit();
          }, onError: controller.addError),
      if (!activeOnly)
        db.collection('teamInvites').snapshots().listen((snapshot) {
          invites = [
            for (final doc in snapshot.docs)
              TeamEntry(
                id: doc.id,
                email: doc.data()['email'] as String? ?? doc.id,
                name: doc.data()['name'] as String? ?? doc.id,
                role: doc.data()['role'] as String? ?? 'csr',
                active: doc.data()['active'] as bool? ?? true,
                invited: true,
              ),
          ];
          emit();
        }, onError: controller.addError),
    ];
    controller.onCancel = () async {
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    };
    return controller.stream;
  }

  @override
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  }) async {
    final address = inviteId(email);
    final cleanName = name.trim().isEmpty
        ? address.split('@').first
        : name.trim();
    // Someone who already uses the Clicksone app: access straight away.
    final users = await db
        .collection('users')
        .where('email', isEqualTo: address)
        .limit(1)
        .get();
    if (users.docs.isNotEmpty) {
      await db.collection('team').doc(users.docs.first.id).set({
        'email': address,
        'name': cleanName,
        'role': role,
        'active': true,
        'invitedBy': member.email,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return false;
    }
    // Anyone else: an invite they accept by signing in to the dashboard.
    await db.collection('teamInvites').doc(address).set({
      'email': address,
      'name': cleanName,
      'role': role,
      'active': true,
      'invitedBy': member.email,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  @override
  Future<InviteEmail> sendInviteEmail(String email) async {
    final sender = auth;
    if (sender == null) return InviteEmail.failed;
    final address = inviteId(email);
    try {
      await sender.sendSignInLinkToEmail(
        email: address,
        actionCodeSettings: ActionCodeSettings(
          url: dashboardUrl({'invite': address}).toString(),
          handleCodeInApp: true,
        ),
      );
      return InviteEmail.sent;
    } on FirebaseAuthException catch (error) {
      return error.code == 'operation-not-allowed'
          ? InviteEmail.notEnabled
          : InviteEmail.failed;
    }
  }

  @override
  Future<void> setTeamActive(TeamEntry entry, bool active) => db
      .collection(entry.invited ? 'teamInvites' : 'team')
      .doc(entry.id)
      .update({
        'active': active,
        if (!entry.invited) 'updatedAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> removeTeamMember(TeamEntry entry) => db
      .collection(entry.invited ? 'teamInvites' : 'team')
      .doc(entry.id)
      .delete();
}
