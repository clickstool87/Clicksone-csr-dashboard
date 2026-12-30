import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import '../data/alert_feed.dart';
import '../data/alert_stub.dart'
    if (dart.library.js_interop) '../data/alert_web.dart';
import '../data/website_inquiries.dart';
import '../data/csr_repository.dart';
import '../data/notice_dismissals.dart';
import '../data/payment_policy.dart';
import 'chat_panel.dart';
import 'client_details.dart';
import 'client_list.dart';
import 'payments_view.dart';
import 'csr_widgets.dart';
import 'notification_bell.dart';

/// Everything the page shares: live orders, chats, clients and offers.
class CsrData {
  const CsrData({
    required this.orders,
    required this.conversations,
    required this.clients,
    required this.loaded,
    this.offers = const [],
    this.services = const [],
    this.quickReplies = const [],
  });

  final List<CsrOrder> orders;
  final List<CsrConversation> conversations;
  final Map<String, CsrClient> clients;
  final List<ChatOffer> offers;
  final List<CsrService> services;
  final List<QuickReply> quickReplies;
  final bool loaded;

  CsrClient client(String uid) => clients[uid] ?? CsrClient.unknown(uid);

  /// A chat's name in lists: the client, then the order number in curly
  /// braces, e.g. "Zainab Abbas {#A1B2C3}".
  String chatLabel(CsrConversation chat) {
    final name = client(chat.userId).name;
    final number =
        order(chat.orderId)?.order.number ??
        (chat.orderId.isEmpty
            ? null
            : '#${(chat.orderId.length > 6 ? chat.orderId.substring(chat.orderId.length - 6) : chat.orderId).toUpperCase()}');
    return number == null ? name : '$name {$number}';
  }

  /// An order's client with the order number, e.g. "Zainab {#A1B2C3}".
  String orderLabel(CsrOrder order) =>
      '${client(order.userId).name} {${order.order.number}}';

  int get unreadChats =>
      conversations.where((chat) => chat.unreadForTeam > 0).length;

  CsrOrder? order(String id) {
    for (final order in orders) {
      if (order.id == id) return order;
    }
    return null;
  }

  ChatOffer? offer(String id) {
    for (final offer in offers) {
      if (offer.id == id) return offer;
    }
    return null;
  }

  /// A client's chats, latest first.
  List<CsrConversation> chatsOf(String uid) => [
    for (final chat in conversations)
      if (chat.userId == uid) chat,
  ];

  /// Everyone with a profile, an order or a chat.
  List<CsrClient> get allClients {
    final ids = {
      ...clients.keys,
      for (final order in orders) order.userId,
      for (final chat in conversations) chat.userId,
    }..remove('');
    final list = [for (final id in ids) client(id)]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// What the bell shows: chats with unread messages and offers the client
  /// answered that the team has not looked at yet, plus orders where the
  /// client wants to pay, asked for a revision or accepted the delivery,
  /// newest first.
  List<TeamNotice> get notices {
    final list = <TeamNotice>[
      for (final chat in conversations)
        if (chat.unreadForTeam > 0 || chat.needsReply)
          TeamNotice(
            id: 'chat-${chat.id}',
            userId: chat.userId,
            conversationId: chat.id,
            title: chat.unreadForTeam == 0
                ? 'Needs Reply · ${client(chat.userId).name}'
                : '${client(chat.userId).name} sent '
                      '${chat.unreadForTeam == 1 ? 'a message' : '${chat.unreadForTeam} messages'}',
            body: chat.lastMessage,
            at: chat.lastMessageAt ?? DateTime.now(),
            sourceAt:
                chat.lastMessageAt ?? DateTime.fromMillisecondsSinceEpoch(0),
          ),
      for (final offer in offers)
        if (!offer.teamSeen &&
            (offer.status == OfferStatus.accepted ||
                offer.status == OfferStatus.declined))
          TeamNotice(
            id: 'offer-${offer.id}',
            userId: offer.userId,
            conversationId: offer.conversationId,
            title:
                '${client(offer.userId).name} '
                '${offer.status == OfferStatus.accepted ? 'accepted' : 'declined'} '
                'your offer',
            body: '${offer.serviceTitle} · ${offer.priceLabel}',
            at: offer.respondedAt ?? offer.createdAt,
            offer: offer,
          ),
      for (final order in orders)
        if (order.order.gateway?.review == true)
          TeamNotice(
            id: 'review-${order.id}',
            userId: order.userId,
            conversationId: order.order.conversationId,
            title: 'Payment review · ${client(order.userId).name}',
            body: '${order.order.number} · ${order.order.formattedPrice}',
            payment: true,
            at: order.order.paidAt ?? order.order.createdAt,
          )
        else if (order.order.gateway == null && order.order.paymentRequested)
          TeamNotice(
            id: 'payment-${order.id}',
            userId: order.userId,
            conversationId: order.order.conversationId,
            title: '${client(order.userId).name} wants to pay',
            body:
                '${order.order.serviceTitle} · ${order.order.formattedPrice}. '
                'Send the payment details in the chat.',
            at: order.order.paymentRequestedAt ?? order.order.createdAt,
            payment: true,
          )
        else if (order.order.revisionRequested)
          TeamNotice(
            id: 'revision-${order.id}-${order.order.revisionsUsed}',
            userId: order.userId,
            conversationId: order.order.conversationId,
            title: '${client(order.userId).name} asked for a revision',
            body:
                '${order.order.serviceTitle} ${order.order.number} · revision '
                '${order.order.revisionsUsed} of '
                '${order.order.revisionsAllowed}',
            at: order.order.revisionRequestedAt!,
            revision: true,
          )
        else if (order.order.status == OrderStatus.completed &&
            !order.order.teamSeen)
          TeamNotice(
            id: 'completed-${order.id}',
            userId: order.userId,
            conversationId: order.order.conversationId,
            title: '${client(order.userId).name} accepted the delivery',
            body:
                '${order.order.serviceTitle} ${order.order.number} is '
                'completed.',
            at: order.order.completedAt ?? DateTime.now(),
            sourceAt: order.order.completedAt ?? order.order.createdAt,
            completed: order,
          ),
    ]..sort((a, b) => b.at.compareTo(a.at));
    return list;
  }
}

/// The whole dashboard on one page: clients on the left, the open chat in
/// the middle and the client's details on the right.
class CsrShell extends StatefulWidget {
  const CsrShell({
    required this.member,
    required this.repository,
    required this.onSignOut,
    super.key,
  });

  final CsrMember member;
  final CsrRepository repository;
  final Future<void> Function() onSignOut;

  @override
  State<CsrShell> createState() => _CsrShellState();
}

class _CsrShellState extends State<CsrShell> {
  final _player = AlertPlayer();
  final _feed = AlertFeed();
  WebsiteInquiries? _website;
  List<TeamNotice> _inquiries = const [];
  void _signal(String source, Iterable<String> events) {
    if (_feed.update(source, events)) _player.play();
  }

  Future<void> _enable({bool preview = false}) async {
    if (!preview && (_player.ready || _player.muted)) return;
    final ready = await _player.unlock();
    if (!mounted) return;
    setState(() {});
    if (preview && ready) _player.play();
    if (preview && !ready) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow audio in this browser and try again.'),
        ),
      );
    }
  }

  String? _client;
  String? _chat;

  /// Medium screens hide the details until asked for.
  bool _detailsOpen = false;
  bool _paymentsOpen = false;

  List<CsrOrder> _orders = const [];
  List<CsrConversation> _conversations = const [];
  Map<String, CsrClient> _clients = const {};
  List<ChatOffer> _offers = const [];
  List<CsrService> _services = const [];
  List<QuickReply> _quickReplies = const [];
  final _loaded = <String>{};
  String? _error;
  final _subscriptions = <StreamSubscription<Object?>>[];
  late final Timer _typingClock;
  bool _typingShown = false;
  late final NoticeDismissals _dismissals;
  DateTime? _clearedThrough;

  bool _showsNotice(TeamNotice notice) {
    final cutoff = _clearedThrough;
    return (cutoff == null || notice.eventAt.isAfter(cutoff)) &&
        !_dismissals.wasOpened(notice.id, notice.eventAt);
  }

  Future<void> _clearNotices() async {
    // Capture the cutoff when confirmation opens. New events arriving while
    // the user decides are still visible, even for the same conversation.
    final cutoff = DateTime.now();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Clear all notifications?'),
        content: const Text(
          'This will clear all notifications from your notification panel.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const ValueKey('csr-clear-notices-confirm'),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = _dismissals.clearThrough(cutoff);
      setState(() => _clearedThrough = saved);
      messenger.showSnackBar(
        const SnackBar(content: Text('Notifications cleared.')),
      );
    } on Object {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not clear notifications on this browser.'),
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    final repository = widget.repository;
    _dismissals = NoticeDismissals(
      projectId: repository is FirestoreCsrRepository
          ? repository.db.app.options.projectId
          : 'clicksone-csr-local-preview',
      accountId: widget.member.uid,
    );
    try {
      _clearedThrough = _dismissals.read();
      _dismissals.restoreOpened();
    } on Object {
      // The notification panel is still available without browser storage.
    }
    void failed(Object error) {
      if (mounted) {
        setState(
          () => _error =
              'Could not load live data. Check that this account has CSR '
              'access and the internet is on.',
        );
      }
    }

    void quiet(Object _) {}

    if (repository is FirestoreCsrRepository &&
        const bool.fromEnvironment('CSR_WEBSITE_INQUIRIES')) {
      _website = WebsiteInquiries(repository.db);
      _subscriptions.add(
        _website!.watch().listen(
          (items) {
            _signal('website', items.map((n) => n.id));
            setState(() => _inquiries = items);
          },
          onError: (Object _) => setState(
            () => _error = 'Website inquiries unavailable. Check team access.',
          ),
        ),
      );
    }
    // Nothing arrives when someone stops typing: hide "Typing..." in time.
    _typingClock = Timer.periodic(const Duration(seconds: 1), (_) {
      final typing = _conversations.any((chat) => chat.clientTyping);
      if (_typingShown && !typing) setState(() {});
      _typingShown = typing;
    });
    _subscriptions
      ..add(
        repository.orders().listen(
          (orders) => setState(() {
            _orders = orders;
            _signal(
              'orders',
              _data.notices
                  .where((n) => !n.id.startsWith('chat-') && n.offer == null)
                  .map((n) => n.id),
            );
            _loaded.add('orders');
          }),
          onError: failed,
        ),
      )
      ..add(
        repository.conversations().listen(
          (list) => setState(() {
            _conversations = list;
            _signal(
              'chats',
              list
                  .where((c) => c.needsReply || c.unreadForTeam > 0)
                  .map(
                    (c) =>
                        '${c.id}:${c.lastMessageAt?.microsecondsSinceEpoch ?? c.lastMessage}',
                  ),
            );
            _typingShown = list.any((chat) => chat.clientTyping);
            _loaded.add('chats');
          }),
          onError: failed,
        ),
      )
      ..add(
        repository.clients().listen(
          (clients) => setState(() => _clients = clients),
          onError: quiet,
        ),
      )
      ..add(
        repository.offers().listen(
          (offers) => setState(() {
            _offers = offers;
            _signal(
              'offers',
              _data.notices.where((n) => n.offer != null).map((n) => n.id),
            );
          }),
          onError: quiet,
        ),
      )
      ..add(
        repository.services().listen(
          (services) => setState(() => _services = services),
          onError: quiet,
        ),
      )
      ..add(
        repository.quickReplies().listen(
          (replies) => setState(() => _quickReplies = replies),
          onError: quiet,
        ),
      );
  }

  @override
  void dispose() {
    _player.dispose();
    _typingClock.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    super.dispose();
  }

  CsrData get _data => CsrData(
    orders: _orders,
    conversations: _conversations,
    clients: _clients,
    offers: _offers,
    services: _services,
    quickReplies: _quickReplies,
    loaded: _loaded.length >= 2,
  );

  void _openClient(String uid, {String? chat}) {
    final chats = _data.chatsOf(uid);
    final unread = chats.where((c) => c.unreadForTeam > 0).firstOrNull;
    setState(() {
      _paymentsOpen = false;
      _client = uid;
      _chat = chat ?? unread?.id ?? chats.firstOrNull?.id;
    });
    // Keep the existing client-wide read receipt. Reply state is per chat.
    for (final c in chats) {
      if (c.unreadForTeam > 0) {
        unawaited(widget.repository.markRead(c.id).catchError((_) {}));
      }
    }
  }

  Future<void> _openNotice(TeamNotice notice) async {
    final inquiry = notice.inquiryId;
    if (inquiry != null) {
      final dialog = showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(notice.title),
          content: SingleChildScrollView(child: SelectableText(notice.body)),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      // Firestore immediately removes this inquiry from the unread stream.
      // On failure its local write rolls back and the agent can retry.
      try {
        await _website!.markSeen(inquiry);
      } catch (_) {
        if (mounted) {
          setState(() => _error = 'Could not mark inquiry as read.');
        }
      }
      await dialog;
      return;
    }
    _dismissals.open(notice.id, notice.eventAt);
    _openClient(notice.userId, chat: notice.conversationId);
    final offer = notice.offer;
    if (offer != null) {
      try {
        await widget.repository.markOfferSeen(offer);
      } on Exception {
        // The local read receipt still applies in this browser.
      }
    }
    final completed = notice.completed;
    if (completed != null) {
      try {
        await widget.repository.markCompletionSeen(completed);
      } on Exception {
        // The local read receipt still applies in this browser.
      }
    }
  }

  /// Runs a change to an order and says how it went. The order may have
  /// changed since the CSR's screen was drawn; then nothing is changed.
  Future<void> _run(
    Future<void> Function() change, {
    required String done,
    required String failed,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    String text;
    try {
      await change();
      text = done;
    } on OrderChangedException {
      text =
          'This order has just changed, so nothing was done. '
          'Check its status and try again.';
    } on ReminderTooSoonException {
      text = 'The client was already reminded in the last 24 hours.';
    } on Exception {
      text = failed;
    }
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm({
    required String title,
    required String text,
    required String yes,
    required String key,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not yet'),
            ),
            FilledButton(
              key: ValueKey(key),
              onPressed: () => Navigator.pop(context, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _deliver(CsrOrder order) async {
    final sure = await _confirm(
      title: 'Mark as delivered?',
      text:
          'Send the finished files in the chat first. The client is then asked '
          'to review ${order.order.serviceTitle} (${order.order.number}).',
      yes: 'Files sent, deliver',
      key: 'deliver-confirm',
    );
    if (sure) await _setStatus(order, OrderStatus.delivered);
  }

  Future<void> _remind(CsrOrder order) => _run(
    () => widget.repository.remindPayment(order),
    done: 'Payment reminder sent for ${order.order.number}.',
    failed: 'Could not send the reminder.',
  );

  Future<void> _markPaid(CsrOrder order) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark as paid?'),
        content: Text(
          'Only do this once ${order.order.formattedPrice} for '
          '${order.order.serviceTitle} (${order.order.number}) has arrived. '
          'The order starts and the client is told.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not yet'),
          ),
          FilledButton(
            key: const ValueKey('mark-paid-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Payment arrived'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await _run(
      () => widget.repository.markPaid(order),
      done:
          '${order.order.number} is paid and in progress. '
          'The client has been notified.',
      failed: 'Could not mark the order as paid.',
    );
  }

  Future<void> _setStatus(CsrOrder order, OrderStatus status) => _run(
    () => widget.repository.setStatus(order, status),
    done:
        '${order.order.number} is now ${status.label}. '
        'The client has been notified.',
    failed: 'Could not change the status.',
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < 760;
    final detailsColumn = width >= 1180;
    final client = _client == null ? null : data.client(_client!);
    final chats = _client == null
        ? const <CsrConversation>[]
        : data.chatsOf(_client!);
    final chat =
        chats.where((c) => c.id == _chat).firstOrNull ?? chats.firstOrNull;

    final list = ClientList(
      data: data,
      selected: _client,
      onSelect: (uid, chat) => _openClient(uid, chat: chat),
    );
    final details = client == null
        ? null
        : ClientDetails(
            key: ValueKey('details-${client.uid}'),
            client: client,
            data: data,
            onSetStatus: _setStatus,
            onMarkPaid: _markPaid,
            onDeliver: _deliver,
            onRemind: _remind,

            revisions: widget.repository.revisions,
            onClose: detailsColumn
                ? null
                : () => setState(() => _detailsOpen = false),
          );
    final Widget middle;
    if (client == null) {
      middle = const _Empty(
        icon: Icons.forum_outlined,
        text: 'Choose a client to open their chat.',
      );
    } else if (chat == null) {
      middle = _Empty(
        icon: Icons.chat_bubble_outline,
        text:
            '${client.name} has no chat yet. A chat starts when they order '
            'a service in the app.',
      );
    } else {
      middle = ChatThread(
        key: ValueKey(chat.id),
        chat: chat,
        chats: chats,
        data: data,
        repository: widget.repository,
        onSwitchChat: (id) => setState(() => _chat = id),
        onBack: phone ? () => setState(() => _client = null) : null,
        onShowDetails: detailsColumn
            ? null
            : () => setState(() => _detailsOpen = true),
      );
    }

    final Widget body;
    if (!data.loaded && _error == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_paymentsOpen) {
      body = PaymentsView(
        orders: data.orders,
        client: data.client,
        onClose: () => setState(() => _paymentsOpen = false),
        onOpen: (c) {
          _detailsOpen = true;
          _openClient(c.userId, chat: c.order.conversationId);
        },
      );
    } else if (phone) {
      body = client == null
          ? list
          : (_detailsOpen && details != null ? details : middle);
    } else {
      body = Row(
        children: [
          SizedBox(width: width >= 1000 ? 330 : 290, child: list),
          const VerticalDivider(width: 1, color: Color(0xFFEDE8F8)),
          Expanded(child: middle),
          if (details != null && (detailsColumn || _detailsOpen)) ...[
            const VerticalDivider(width: 1, color: Color(0xFFEDE8F8)),
            SizedBox(width: 330, child: details),
          ],
        ],
      );
    }

    final soundOn = !_player.muted && _player.ready;
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4FB),
      body: Listener(
        onPointerUp: (_) => _enable(),
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(
                member: widget.member,
                onPayments: () =>
                    setState(() => _paymentsOpen = !_paymentsOpen),
                onClearNotices: _clearNotices,
                notices:
                    [
                        ...data.notices,
                        ..._inquiries,
                      ].where(_showsNotice).toList()
                      ..sort((a, b) => b.eventAt.compareTo(a.eventAt)),
                sound: IconButton(
                  key: const ValueKey('csr-sound'),
                  tooltip: _player.muted || !_player.ready
                      ? 'Enable and test notification sound'
                      : 'Mute notifications · hold to test',
                  icon: Icon(
                    _player.muted
                        ? Icons.volume_off
                        : _player.ready
                        ? Icons.volume_up
                        : Icons.volume_mute,
                  ),
                  onLongPress: () {
                    _player.mute(false);
                    _enable(preview: true);
                  },
                  onPressed: () {
                    if (soundOn) {
                      setState(() => _player.mute(true));
                    } else {
                      _player.mute(false);
                      _enable(preview: true);
                    }
                  },
                ),
                onOpenNotice: _openNotice,
                onSignOut: widget.onSignOut,
              ),
              if (_error != null)
                MaterialBanner(
                  content: Text(_error!),
                  actions: [
                    TextButton(
                      onPressed: () => setState(() => _error = null),
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: ClicksoneColors.purpleSoft,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Icon(icon, size: 34, color: ClicksoneColors.purple),
          ),
          const SizedBox(height: 16),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ClicksoneColors.mutedText,
              fontSize: 15,
            ),
          ),
        ],
      ),
    ),
  );
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.member,
    required this.onPayments,
    required this.notices,
    required this.sound,
    required this.onOpenNotice,
    required this.onClearNotices,
    required this.onSignOut,
  });

  final CsrMember member;
  final VoidCallback onPayments;
  final List<TeamNotice> notices;
  final Widget sound;
  final ValueChanged<TeamNotice> onOpenNotice;
  final VoidCallback onClearNotices;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) => Container(
    padding: MediaQuery.sizeOf(context).width < 400
        ? const EdgeInsets.symmetric(horizontal: 4, vertical: 10)
        : const EdgeInsets.fromLTRB(20, 10, 12, 10),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFEDE8F8))),
    ),
    child: Row(
      children: [
        Expanded(
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/brand/clicksone-emblem.png',
                  width: 36,
                  height: 36,
                ),
              ),
              const SizedBox(width: 10),
              const Flexible(
                child: Text(
                  'Clicksone CSR',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 760)
          TextButton.icon(
            onPressed: onPayments,
            icon: const Icon(Icons.credit_card),
            label: const Text('Payments'),
          )
        else
          IconButton(
            onPressed: onPayments,
            tooltip: 'Payments',
            icon: const Icon(Icons.credit_card),
          ),
        sound,
        NotificationBell(
          notices: notices,
          onOpen: onOpenNotice,
          onClear: onClearNotices,
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: member.email,
          child: Avatar(
            CsrClient(uid: member.uid, name: member.name),
            size: 32,
          ),
        ),
        if (MediaQuery.sizeOf(context).width >= 600) ...[
          const SizedBox(width: 10),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Text(
                'Customer support',
                style: TextStyle(
                  color: ClicksoneColors.mutedText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(width: 6),
        IconButton(
          key: const ValueKey('csr-sign-out'),
          tooltip: 'Sign out',
          onPressed: onSignOut,
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
  );
}
