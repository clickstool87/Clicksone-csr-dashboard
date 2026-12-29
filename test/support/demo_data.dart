import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:clicksone_csr_dashboard/csr/data/csr_auth.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_models.dart';
import 'package:clicksone_csr_dashboard/csr/data/csr_repository.dart';
import 'package:clicksone_csr_dashboard/csr/data/payment_policy.dart';
import 'package:clicksone_csr_dashboard/features/messages/data/chat_attachments.dart'
    show AttachmentUpload;

/// Sample data for tests only (the dashboard itself always uses the live
/// Firestore data). Changes stay in memory.
class DemoCsrRepository implements CsrRepository {
  DemoCsrRepository({DateTime? now, this.paymentExpiry = const PaymentExpiry()})
    : _now = now ?? DateTime.now() {
    _seed();
    _seedOffers();
  }

  /// One offer Ayesha accepted and the team has not looked at yet, so the
  /// bell has something to show.
  void _seedOffers() {
    _offers.add(
      ChatOffer(
        id: 'demo-offer-0',
        userId: 'demo-ayesha',
        conversationId: 'co1',
        serviceId: 'branding-identity',
        serviceTitle: 'Branding & Brand Identity',
        specialistName: 'Icon',
        description:
            'A darker purple version of the logo, plus a version without '
            'the tagline, with all source files.',
        price: 60,
        deliveryDays: 2,
        revisions: 2,
        includes: const ['Source file'],
        status: OfferStatus.accepted,
        createdAt: _now.subtract(const Duration(minutes: 30)),
        respondedAt: _now.subtract(const Duration(minutes: 5)),
        teamSeen: false,
      ),
    );
    final chat = _messages['co1'];
    chat?.add(
      CsrMessage(
        id: 'co1-offer',
        text: 'Custom offer: Branding & Brand Identity (\$60)',
        fromTeam: true,
        at: _now.subtract(const Duration(minutes: 30)),
        offerId: 'demo-offer-0',
      ),
    );
    chat?.sort((a, b) => a.at.compareTo(b.at));
  }

  final DateTime _now;
  final _orders = <CsrOrder>[];
  final _conversations = <CsrConversation>[];
  final _messages = <String, List<CsrMessage>>{};
  final _clients = <String, CsrClient>{};
  final _files = <String, Uint8List>{};
  final _offers = <ChatOffer>[];
  final _quickReplies = <QuickReply>[];
  final _team = <TeamEntry>[
    const TeamEntry(
      id: 'demo-csr',
      email: 'csr@demo',
      name: 'Demo CSR',
      role: 'admin',
      active: true,
    ),
    const TeamEntry(
      id: 'demo-hina',
      email: 'hina@example.com',
      name: 'Hina Raza',
      role: 'csr',
      active: true,
    ),
  ];
  final _changed = StreamController<void>.broadcast();

  /// Typing stamps sent, for tests.
  final typingSent = <String>[];

  Stream<T> _watch<T>(T Function() read) async* {
    yield read();
    yield* _changed.stream.map((_) => read());
  }

  @override
  Stream<List<CsrOrder>> orders() => _watch(() => List.of(_orders));

  @override
  Stream<List<CsrConversation>> conversations() => _watch(() {
    final list = List.of(_conversations)
      ..sort(
        (a, b) => (b.lastMessageAt ?? _now).compareTo(a.lastMessageAt ?? _now),
      );
    return list;
  });

  @override
  Stream<List<CsrMessage>> messages(String conversationId) =>
      _watch(() => List.of(_messages[conversationId] ?? const <CsrMessage>[]));

  @override
  Stream<Map<String, CsrClient>> clients() => _watch(() => Map.of(_clients));

  @override
  Future<void> setStatus(CsrOrder order, OrderStatus status) async {
    final index = _orders.indexWhere((item) => item.id == order.id);
    if (index < 0) return;
    _orders[index] = CsrOrder(
      order: order.order.copyWith(
        status: status,
        deliveredAt: status == OrderStatus.delivered ? DateTime.now() : null,
        completedAt: status == OrderStatus.completed ? DateTime.now() : null,
      ),
      userId: order.userId,
    );
    _changed.add(null);
  }

  @override
  final PaymentExpiry paymentExpiry;

  final _revisions = <String, List<OrderRevision>>{};

  @override
  Stream<List<OrderRevision>> revisions(String orderId) =>
      _watch(() => List.of(_revisions[orderId] ?? const []));

  void _update(String id, ServiceOrder Function(ServiceOrder) change) {
    final index = _orders.indexWhere((item) => item.id == id);
    _orders[index] = CsrOrder(
      order: change(_orders[index].order),
      userId: _orders[index].userId,
    );
    _changed.add(null);
  }

  /// The client asks for changes, as the client dashboard would.
  void clientRequestsRevision(String id, String description) =>
      _update(id, (order) {
        (_revisions[id] ??= []).insert(
          0,
          OrderRevision(
            number: order.revisionsUsed + 1,
            description: description,
            requestedAt: DateTime.now(),
          ),
        );
        return order.copyWith(
          status: OrderStatus.inProgress,
          revisionsUsed: order.revisionsUsed + 1,
          revisionRequestedAt: DateTime.now(),
        );
      });

  /// The client accepts the delivery, as the client dashboard would.
  void clientAcceptsDelivery(String id) => _update(
    id,
    (order) => order.copyWith(
      status: OrderStatus.completed,
      completedAt: DateTime.now(),
      teamSeen: false,
    ),
  );

  @override
  Future<void> remindPayment(CsrOrder order) async => _update(
    order.id,
    (order) => order.copyWith(lastReminderAt: DateTime.now()),
  );

  @override
  Future<void> cancelExpired(CsrOrder order) async => _update(
    order.id,
    (order) => order.copyWith(status: OrderStatus.cancelled),
  );

  @override
  Future<void> markCompletionSeen(CsrOrder order) async =>
      _update(order.id, (order) => order.copyWith(teamSeen: true));

  /// Adds an order, for tests that need one in a certain state.
  void addOrder(CsrOrder order) {
    _orders.removeWhere((item) => item.id == order.id);
    _orders.insert(0, order);
    _changed.add(null);
  }

  @override
  Future<void> markPaid(CsrOrder order) async {
    final index = _orders.indexWhere((item) => item.id == order.id);
    _orders[index] = CsrOrder(
      order: order.order.copyWith(
        status: OrderStatus.inProgress,
        paymentStatus: 'paid',
        paidAt: DateTime.now(),
      ),
      userId: order.userId,
    );
    _changed.add(null);
  }

  @override
  Future<void> sendAttachment(
    CsrConversation conversation, {
    required String name,
    required String mime,
    required Uint8List bytes,
    required bool isImage,
    AttachmentUpload? upload,
  }) async {
    final id = 'demo-file-${_files.length}';
    _files[id] = bytes;
    final attachment = MessageAttachment(
      id: id,
      name: name,
      mime: mime,
      size: bytes.length,
      parts: 1,
      isImage: isImage,
    );
    await reply(
      conversation,
      attachment.fallbackText,
      attachment: attachment,
      preview: isImage ? 'Sent a photo' : 'Sent a file: $name',
    );
  }

  @override
  String get memberId => 'demo-csr';

  @override
  Future<void> react(
    String conversationId,
    String messageId,
    String? emoji,
  ) async {
    final list = _messages[conversationId];
    if (list == null) return;
    final i = list.indexWhere((m) => m.id == messageId);
    if (i < 0) return;
    final old = list[i];
    final reactions = {...old.reactions};
    if (emoji == null) {
      reactions.remove(memberId);
    } else {
      reactions[memberId] = emoji;
    }
    list[i] = CsrMessage(
      id: old.id,
      senderId: old.senderId,
      edited: old.edited,
      deleted: old.deleted,
      text: old.text,
      fromTeam: old.fromTeam,
      at: old.at,
      attachment: old.attachment,
      reactions: reactions,
    );
    _changed.add(null);
  }

  @override
  Future<Uint8List> attachmentBytes(
    String conversationId,
    MessageAttachment attachment,
  ) async => _files[attachment.id] ?? (throw StateError('No such file'));

  @override
  Future<void> reply(
    CsrConversation conversation,
    String text, {
    MessageAttachment? attachment,
    String? preview,
    String? offerId,
  }) async {
    final body = text.trim();
    if (body.isEmpty) return;
    final list = _messages.putIfAbsent(conversation.id, () => []);
    final now = DateTime.now();
    list.add(
      CsrMessage(
        id: 'm${list.length}',
        text: body,
        senderId: memberId,
        fromTeam: true,
        at: now,
        attachment: attachment,
        offerId: offerId,
      ),
    );
    _replace(
      conversation.id,
      (old) => CsrConversation(
        id: old.id,
        userId: old.userId,
        title: old.title,
        orderId: old.orderId,
        lastMessage: preview ?? body,
        lastMessageAt: now,
        lastFromTeam: true,
      ),
    );
  }

  @override
  Future<void> changeMessage(
    String chatId,
    CsrMessage original,
    String? replacement,
  ) async {
    final list = _messages[chatId]!;
    final i = list.indexWhere((m) => m.id == original.id);
    final old = list[i];
    if (!old.canChange(memberId)) throw StateError('Expired');
    list[i] = CsrMessage(
      id: old.id,
      at: old.at,
      fromTeam: true,
      senderId: memberId,
      text: replacement ?? 'Message deleted',
      edited: replacement != null,
      deleted: replacement == null,
    );
    if (i == list.length - 1) {
      _replace(
        chatId,
        (chat) => CsrConversation(
          id: chat.id,
          userId: chat.userId,
          title: chat.title,
          orderId: chat.orderId,
          lastMessage: list[i].text,
          lastMessageAt: chat.lastMessageAt,
          lastFromTeam: true,
        ),
      );
    } else {
      _changed.add(null);
    }
  }

  @override
  Future<void> markRead(String conversationId) async {
    _replace(
      conversationId,
      (old) => CsrConversation(
        id: old.id,
        userId: old.userId,
        title: old.title,
        orderId: old.orderId,
        lastMessage: old.lastMessage,
        lastMessageAt: old.lastMessageAt,
        lastFromTeam: old.lastFromTeam,
      ),
    );
  }

  @override
  Future<void> typing(String conversationId) async =>
      typingSent.add(conversationId);

  @override
  Stream<List<TeamEntry>> team({bool activeOnly = false}) => _watch(
    () => [
      for (final entry in _team)
        if (!activeOnly || (entry.active && !entry.invited)) entry,
    ],
  );

  /// Invite emails sent, for tests.
  final invitesSent = <String>[];

  @override
  Future<InviteEmail> sendInviteEmail(String email) async {
    invitesSent.add(email);
    return InviteEmail.sent;
  }

  @override
  Future<bool> addTeamMember({
    required String email,
    required String name,
    required String role,
  }) async {
    final address = email.trim().toLowerCase();
    _team.removeWhere((entry) => entry.email == address);
    _team.add(
      TeamEntry(
        id: address,
        email: address,
        name: name.trim().isEmpty ? address.split('@').first : name.trim(),
        role: role,
        active: true,
        invited: true,
      ),
    );
    _changed.add(null);
    return true;
  }

  @override
  Future<void> setTeamActive(TeamEntry entry, bool active) async {
    final index = _team.indexWhere((item) => item.id == entry.id);
    if (index < 0) return;
    _team[index] = TeamEntry(
      id: entry.id,
      email: entry.email,
      name: entry.name,
      role: entry.role,
      active: active,
      invited: entry.invited,
    );
    _changed.add(null);
  }

  @override
  Future<void> removeTeamMember(TeamEntry entry) async {
    _team.removeWhere((item) => item.id == entry.id);
    _changed.add(null);
  }

  @override
  Stream<List<CsrService>> services() => _watch(() => demoServices);

  @override
  Stream<List<ChatOffer>> offers() => _watch(
    () => List.of(_offers)..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  );

  @override
  Future<void> sendOffer(CsrConversation conversation, OfferDraft draft) async {
    final offer = ChatOffer(
      id: 'demo-offer-${_offers.length + 1}',
      userId: conversation.userId,
      conversationId: conversation.id,
      serviceId: draft.serviceId,
      serviceTitle: draft.serviceTitle,
      specialistName: draft.specialistName,
      description: draft.description,
      price: draft.price,
      deliveryDays: draft.deliveryDays,
      revisions: draft.revisions,
      includes: draft.includes,
      askRequirements: draft.askRequirements,
      expiresAt: draft.expiresInDays == null
          ? null
          : DateTime.now().add(Duration(days: draft.expiresInDays!)),
      status: OfferStatus.pending,
      createdAt: DateTime.now(),
    );
    _offers.add(offer);
    await reply(
      conversation,
      offer.chatText,
      offerId: offer.id,
      preview: 'Sent a custom offer',
    );
  }

  /// Demo only: the client answers an offer, as the app would.
  void answerOfferAsClient(String offerId, {required bool accept}) {
    final i = _offers.indexWhere((o) => o.id == offerId);
    if (i < 0) return;
    _offers[i] = _offers[i].copyWith(
      status: accept ? OfferStatus.accepted : OfferStatus.declined,
      teamSeen: false,
      at: DateTime.now(),
    );
    _changed.add(null);
  }

  @override
  Future<void> withdrawOffer(ChatOffer offer) async {
    final i = _offers.indexWhere((o) => o.id == offer.id);
    if (i < 0) return;
    _offers[i] = _offers[i].copyWith(status: OfferStatus.withdrawn);
    _changed.add(null);
  }

  @override
  Future<void> markOfferSeen(ChatOffer offer) async {
    final i = _offers.indexWhere((o) => o.id == offer.id);
    if (i < 0) return;
    _offers[i] = _offers[i].copyWith(teamSeen: true);
    _changed.add(null);
  }

  @override
  Stream<List<QuickReply>> quickReplies() =>
      _watch(() => List.of(_quickReplies));

  @override
  Future<void> addQuickReply(String text) async {
    _quickReplies.add(
      QuickReply(id: 'demo-qr-${_quickReplies.length + 1}', text: text.trim()),
    );
    _changed.add(null);
  }

  @override
  Future<void> removeQuickReply(QuickReply reply) async {
    _quickReplies.removeWhere((r) => r.id == reply.id);
    _changed.add(null);
  }

  void _replace(String id, CsrConversation Function(CsrConversation) change) {
    final index = _conversations.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _conversations[index] = change(_conversations[index]);
    _changed.add(null);
  }

  void _seed() {
    const people = [
      ('demo-ayesha', 'Ayesha Khan', 'ayesha.khan@example.com'),
      ('demo-bilal', 'Bilal Ahmed', 'bilal.ahmed@example.com'),
      ('demo-sara', 'Sara Malik', 'sara.malik@example.com'),
    ];
    for (final (uid, name, email) in people) {
      _clients[uid] = CsrClient(
        uid: uid,
        name: name,
        email: email,
        joinedAt: _now.subtract(Duration(days: 40 + uid.length * 9)),
        location: switch (uid) {
          'demo-ayesha' => 'Lahore, Pakistan',
          'demo-bilal' => 'Dubai, United Arab Emirates',
          _ => 'Karachi, Pakistan',
        },
      );
    }
    const plan = [
      (
        'o1',
        'demo-ayesha',
        'branding',
        'Branding & Brand Identity',
        'Icon',
        'Business',
        180,
        OrderStatus.inProgress,
        30,
      ),
      (
        'o2',
        'demo-ayesha',
        'ui-ux',
        'UI/UX Design',
        'Nexa',
        'Standard',
        280,
        OrderStatus.pending,
        5,
      ),
      (
        'o3',
        'demo-bilal',
        'web',
        'Web Development',
        'Aksel',
        'Premium',
        900,
        OrderStatus.delivered,
        300,
      ),
      (
        'o4',
        'demo-sara',
        'social',
        'Social Media Marketing',
        'Lyra',
        'Basic',
        150,
        OrderStatus.pending,
        50,
      ),
      (
        'o5',
        'demo-bilal',
        'video',
        'Video Production',
        'Victor',
        'Standard',
        450,
        OrderStatus.completed,
        4000,
      ),
    ];
    for (final (
          id,
          uid,
          service,
          title,
          specialist,
          package,
          price,
          status,
          minutesAgo,
        )
        in plan) {
      _orders.add(
        CsrOrder(
          userId: uid,
          order: ServiceOrder(
            id: 'DEMO${id.toUpperCase()}',
            serviceId: service,
            serviceTitle: title,
            specialistName: specialist,
            packageId: package.toLowerCase(),
            packageName: package,
            packageDetails: '$package package',
            price: price,
            deliveryTime: '5-7 days',
            requirements: 'Demo order: details the client typed on Order Now.',
            status: status,
            createdAt: _now.subtract(Duration(minutes: minutesAgo)),
            conversationId: 'c$id',
            isDemo: true,
          ),
        ),
      );
    }
    const chats = [
      (
        'co1',
        'demo-ayesha',
        'Branding & Brand Identity',
        'o1',
        2,
        [
          (false, 'Hi! I need a logo for my clothing brand.'),
          (true, 'Great choice! Our designer has shared the first concepts.'),
          (false, 'Can we try a darker purple?'),
          (false, 'Also a version without the tagline please.'),
        ],
      ),
      (
        'co2',
        'demo-ayesha',
        'UI/UX Design',
        'o2',
        1,
        [(false, 'Hello, I just ordered the Standard package.')],
      ),
      (
        'co4',
        'demo-sara',
        'Social Media Marketing',
        'o4',
        0,
        [
          (false, 'When will the first posts be ready?'),
          (true, 'The first three posts will be with you on Friday.'),
        ],
      ),
    ];
    var minutes = 3;
    for (final (id, uid, title, orderId, unread, lines) in chats) {
      _messages[id] = [
        for (final (i, (team, text)) in lines.indexed)
          CsrMessage(
            id: '$id-$i',
            text: text,
            fromTeam: team,
            at: _now.subtract(Duration(minutes: minutes + 10 - i)),
          ),
      ];
      _conversations.add(
        CsrConversation(
          id: id,
          userId: uid,
          title: title,
          orderId: 'DEMO${orderId.toUpperCase()}',
          lastMessage: lines.last.$2,
          lastMessageAt: _now.subtract(Duration(minutes: minutes)),
          unreadForTeam: unread,
          lastFromTeam: lines.last.$1,
        ),
      );
      minutes += 40;
    }
  }
}

/// The 14 Clicksone services, for the demo (live data reads `services`).
const demoServices = [
  CsrService(
    id: 'branding-identity',
    title: 'Branding & Brand Identity',
    specialistName: 'Icon',
    color: Color(0xFFF97316),
  ),
  CsrService(
    id: 'ui-ux-design',
    title: 'UI/UX Design',
    specialistName: 'Nexa',
    color: Color(0xFF8B5CF6),
  ),
  CsrService(
    id: 'website-design',
    title: 'Website & Web Design',
    specialistName: 'Aksel',
    color: Color(0xFF14B8A6),
  ),
  CsrService(
    id: 'presentation-design',
    title: 'Presentation Design',
    specialistName: 'Lyra',
    color: Color(0xFFDB2777),
  ),
  CsrService(
    id: 'print-publication',
    title: 'Print & Publication',
    specialistName: 'Victor',
    color: Color(0xFF7C3AED),
  ),
  CsrService(
    id: 'motion-graphics',
    title: 'Motion Graphics',
    specialistName: 'Ziva',
    color: Color(0xFFA855F7),
  ),
  CsrService(
    id: 'video-multimedia',
    title: 'Video & Multimedia',
    specialistName: 'Jinpark',
    color: Color(0xFFE11D48),
  ),
  CsrService(
    id: 'graphic-design',
    title: 'Graphic Design',
    specialistName: 'Nero',
    color: Color(0xFF6D28D9),
  ),
  CsrService(
    id: 'illustration-art',
    title: 'Illustration & Art',
    specialistName: 'Blaze',
    color: Color(0xFF3B82F6),
  ),
  CsrService(
    id: 'social-media-design',
    title: 'Social Media Design',
    specialistName: 'Knox',
    color: Color(0xFFFB923C),
  ),
  CsrService(
    id: 'advertising-marketing',
    title: 'Advertising & Marketing',
    specialistName: 'Nova',
    color: Color(0xFFF59E0B),
  ),
  CsrService(
    id: 'ecommerce-design',
    title: 'Ecommerce Design',
    specialistName: 'Zora',
    color: Color(0xFF22C55E),
  ),
  CsrService(
    id: 'email-newsletter',
    title: 'Email & Newsletter',
    specialistName: 'Jacks',
    color: Color(0xFF2563EB),
  ),
  CsrService(
    id: 'fashion-apparel',
    title: 'Fashion & Apparel',
    specialistName: 'Goldie',
    color: Color(0xFFEAB308),
  ),
];

/// For tests: anyone gets in as a sample CSR.
class DemoCsrAuth implements CsrAuth {
  static const _member = CsrMember(
    uid: 'demo-csr',
    email: 'csr@demo',
    name: 'ClicksOne Team',
    role: 'admin',
  );

  @override
  Future<CsrMember?> current() async => null;

  @override
  Future<CsrMember> signInWithGoogle() async => _member;

  @override
  Future<void> sendSignInLink() async {}

  @override
  Future<CsrMember?> completeSignInLink(Uri link) async => null;

  @override
  Future<void> signOut() async {}
}
