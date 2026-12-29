import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

import '../../app/theme.dart';
import '../../features/messages/data/chat_attachments.dart'
    show AttachmentUpload;
import '../../features/messages/widgets/chat_attachment_widgets.dart';
import '../../features/messages/widgets/message_reactions.dart';
import '../../features/messages/widgets/offer_card.dart';
import '../data/csr_models.dart';
import '../data/csr_repository.dart';
import 'csr_shell.dart';
import 'emoji_picker.dart';
import 'offer_dialogs.dart';
import 'reply_quote.dart';
import 'csr_widgets.dart';

/// The open chat in the middle of the page: messages, offers and the reply
/// box with attachments, emoji, quick replies and Create an offer.
class ChatThread extends StatefulWidget {
  const ChatThread({
    required this.chat,
    required this.chats,
    required this.data,
    required this.repository,
    required this.onSwitchChat,
    this.onBack,
    this.onShowDetails,
    super.key,
  });

  final CsrConversation chat;

  /// All of this client's chats (one per order), to switch between.
  final List<CsrConversation> chats;
  final CsrData data;
  final CsrRepository repository;
  final ValueChanged<String> onSwitchChat;

  /// Narrow screens: back to the client list.
  final VoidCallback? onBack;

  /// When the details panel is hidden: shows it.
  final VoidCallback? onShowDetails;

  @override
  State<ChatThread> createState() => _ThreadState();
}

class _ThreadState extends State<ChatThread> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final Stream<List<CsrMessage>> _messages = widget.repository.messages(
    widget.chat.id,
  );
  bool _sending = false;
  bool _locatingQuote = false;
  final _quoteAnchors = <String, GlobalKey>{};

  /// Photos and files picked but not sent: shown above the reply box so a
  /// wrong pick can be removed before Send.
  final _staged = <PickedAttachment>[];

  /// Photos and files being uploaded, shown at the end of the chat.
  final _uploading = <PickedAttachment>[];

  /// How far each picked file's upload is; kept after a failure so Send
  /// continues it.
  final _uploads = Expando<AttachmentUpload>();

  AttachmentUpload _uploadOf(PickedAttachment file) =>
      _uploads[file] ??= AttachmentUpload();

  @override
  void initState() {
    super.initState();
    _markRead();
  }

  @override
  void didUpdateWidget(ChatThread old) {
    super.didUpdateWidget(old);
    _markRead();
  }

  void _markRead() {
    if (widget.chat.unreadForTeam > 0) {
      unawaited(widget.repository.markRead(widget.chat.id).catchError((_) {}));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Sends the picked photos and files (one message each), then the text.
  Future<void> _send() async {
    final text = _text.text.trim();
    if ((text.isEmpty && _staged.isEmpty) || _sending) return;
    final files = [..._staged];
    setState(() {
      _sending = true;
      _staged.clear();
      _uploading.addAll(files);
    });
    _toBottom();
    final failed = <PickedAttachment>[];
    for (final file in files) {
      try {
        await widget.repository.sendAttachment(
          widget.chat,
          name: file.name,
          mime: file.mime,
          bytes: file.bytes,
          isImage: file.isImage,
          upload: _uploadOf(file),
        );
      } on Exception {
        failed.add(file);
      }
      if (mounted) setState(() => _uploading.remove(file));
    }
    var textFailed = false;
    if (text.isNotEmpty) {
      try {
        await widget.repository.reply(widget.chat, text);
        _text.clear();
      } on Exception {
        textFailed = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _sending = false;
      _staged.insertAll(0, failed);
    });
    if (failed.isNotEmpty || textFailed) {
      _say(
        failed.isEmpty
            ? 'Could not send. Please try again.'
            : 'Could not send ${failed.length == 1 ? failed.first.name : '${failed.length} files'}. '
                  'They are still above the reply box: click Send to try again.',
      );
    }
  }

  Future<void> _attach() async {
    final room = maxPickedAttachments - _staged.length;
    if (room <= 0 || _sending) return;
    final PickedFiles picked;
    try {
      picked = await pickChatAttachments(context, limit: room);
    } on Exception {
      _say('Could not open your files. Please try again.');
      return;
    }
    if (!mounted) return;
    final tooBig = picked.tooBigMessage;
    if (tooBig != null) _say(tooBig);
    if (picked.files.isNotEmpty) {
      setState(() => _staged.addAll(picked.files.take(room)));
    }
  }

  Widget _options(CsrMessage message) => PopupMenuButton<String>(
    key: ValueKey('options-${message.id}'),
    tooltip: 'Message options',
    icon: const Icon(Icons.more_horiz, size: 19),
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints(minWidth: 128),
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'Reply', child: Text('Reply')),
      if (message.canChange(widget.repository.memberId)) ...[
        if (message.attachment == null)
          const PopupMenuItem(value: 'Edit', child: Text('Edit')),
        const PopupMenuItem(value: 'Delete', child: Text('Delete')),
      ],
    ],
    onSelected: (action) => _messageAction(message, action),
  );

  Future<void> _messageAction(CsrMessage message, String action) async {
    final reply = action == 'Reply';
    final deleting = action == 'Delete';
    final snippet = message.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    final quote = snippet.characters.take(100).toString();
    final prefix = reply ? '↪ “$quote”\n' : '';
    var draft = action == 'Edit' ? message.text : '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(deleting ? 'Delete message?' : action),
          content: SizedBox(
            width: 390,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (reply) ...[
                    ReplyInset(
                      CsrReplyQuote.original(
                        message,
                        widget.data.client(widget.chat.userId).name,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (deleting)
                    Text(quote, maxLines: 3, overflow: TextOverflow.ellipsis),
                  if (deleting)
                    const Text(
                      'This replaces the message in chat. Copies in notifications or downloads may remain.',
                    )
                  else
                    TextFormField(
                      initialValue: draft,
                      autofocus: true,
                      minLines: 2,
                      maxLines: 6,
                      maxLength: 2000 - prefix.length,
                      onChanged: (v) => refresh(() => draft = v),
                      decoration: const InputDecoration(
                        hintText: 'Write a message',
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  !deleting &&
                      (draft.trim().isEmpty ||
                          draft.length + prefix.length > 2000)
                  ? null
                  : () => Navigator.pop(dialog, draft.trim()),
              child: Text(
                reply
                    ? 'Send'
                    : deleting
                    ? 'Delete'
                    : 'Save',
              ),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    try {
      if (reply) {
        await widget.repository.reply(widget.chat, '$prefix$result');
        if (mounted) _toBottom();
      } else {
        await widget.repository.changeMessage(
          widget.chat.id,
          message,
          deleting ? null : result,
        );
      }
    } catch (_) {
      if (mounted) {
        _say(
          reply
              ? 'Reply failed. Please try again.'
              : 'Could not change the message. Check permissions and the 15-minute limit.',
        );
      }
    }
  }

  Future<void> _react(String messageId, String? emoji) async {
    try {
      await widget.repository.react(widget.chat.id, messageId, emoji);
    } on Exception {
      _say('Could not add the reaction. Please try again.');
    }
  }

  /// Adds [text] where the cursor is in the reply box.
  void _insert(String text) {
    final value = _text.value;
    final start = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid ? value.selection.end : start;
    final next = value.text.replaceRange(start, end, text);
    _text.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    _focus.requestFocus();
  }

  Future<void> _emoji(BuildContext anchor) async {
    final emoji = await showEmojiPicker(anchor);
    if (emoji != null) _insert(emoji);
  }

  Future<void> _quickReply(BuildContext anchor) async {
    final choice = await showQuickReplies(
      anchor,
      saved: widget.data.quickReplies,
      current: _text.text,
      onSave: (text) => widget.repository.addQuickReply(text),
      onRemove: (reply) => widget.repository.removeQuickReply(reply),
    );
    if (choice == null) return;
    _text.value = TextEditingValue(
      text: choice,
      selection: TextSelection.collapsed(offset: choice.length),
    );
    _focus.requestFocus();
  }

  Future<void> _createOffer() async {
    final draft = await showCreateOffer(
      context,
      services: widget.data.services,
      client: widget.data.client(widget.chat.userId),
    );
    if (draft == null || !mounted) return;
    try {
      await widget.repository.sendOffer(widget.chat, draft);
      _say('Offer sent. The client can accept or decline it in the app.');
      _toBottom();
    } on Exception {
      _say('Could not send the offer. Please try again.');
    }
  }

  Future<void> _withdraw(ChatOffer offer) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw this offer?'),
        content: Text(
          'The client will no longer be able to accept '
          '${offer.serviceTitle} for ${offer.priceLabel}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            key: const ValueKey('withdraw-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    try {
      await widget.repository.withdrawOffer(offer);
    } on Exception {
      _say('Could not withdraw the offer. Please try again.');
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Stays at the newest message while photos load and take their space,
  /// unless the reader has scrolled up.
  bool _pinned = true;

  bool _onScroll(ScrollNotification scroll) {
    if (scroll is UserScrollNotification &&
        scroll.direction == ScrollDirection.forward) {
      _pinned = false;
    } else if (scroll.metrics.extentAfter < 40) {
      _pinned = true;
    }
    return false;
  }

  bool _onGrow(ScrollMetricsNotification change) {
    if (_pinned && change.metrics.extentAfter > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pinned && _scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
    return false;
  }

  Future<void> _openQuote(String id, int from, int to) async {
    if (_locatingQuote || !_scroll.hasClients) return;
    _locatingQuote = true;
    _pinned = false;
    try {
      for (
        var step = 0;
        step < (from - to).abs() + 2 && mounted && _scroll.hasClients;
        step++
      ) {
        final target = _quoteAnchors[id]?.currentContext;
        if (target != null && target.mounted) {
          await Scrollable.ensureVisible(
            target,
            alignment: 0.25,
            duration: const Duration(milliseconds: 220),
          );
          return;
        }
        final metrics = _scroll.position;
        final direction = to < from ? -1 : 1;
        final next =
            (metrics.pixels + direction * metrics.viewportDimension * 0.8)
                .clamp(metrics.minScrollExtent, metrics.maxScrollExtent);
        if (next == metrics.pixels) break;
        _scroll.jumpTo(next);
        await WidgetsBinding.instance.endOfFrame;
      }
      _say('The original message is outside the current view.');
    } finally {
      _locatingQuote = false;
    }
  }

  void _toBottom() {
    if (_locatingQuote) return;
    _pinned = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final client = widget.data.client(widget.chat.userId);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          color: Colors.white,
          child: Row(
            children: [
              if (widget.onBack != null)
                IconButton(
                  tooltip: 'Back to clients',
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back),
                ),
              Avatar(client),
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
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    if (widget.chats.length > 1)
                      _ChatSwitcher(
                        chats: widget.chats,
                        data: widget.data,
                        current: widget.chat,
                        onSwitch: widget.onSwitchChat,
                      )
                    else
                      Text(
                        widget.chat.clientTyping
                            ? 'Typing...'
                            : widget.data.chatLabel(widget.chat),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.chat.clientTyping
                              ? ClicksoneColors.purple
                              : ClicksoneColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.onShowDetails != null)
                IconButton(
                  key: const ValueKey('show-details'),
                  tooltip: 'Client details',
                  onPressed: widget.onShowDetails,
                  icon: const Icon(Icons.info_outline),
                ),
            ],
          ),
        ),
        const Divider(height: 1, color: Color(0xFFEDE8F8)),
        Expanded(
          child: StreamBuilder<List<CsrMessage>>(
            stream: _messages,
            builder: (context, snapshot) {
              final messages = snapshot.data;
              if (messages == null) {
                return const Center(child: CircularProgressIndicator());
              }
              if (_pinned) _toBottom();
              final byId = {
                for (final message in messages) message.id: message,
              };
              final indices = {
                for (var i = 0; i < messages.length; i++) messages[i].id: i,
              };
              _quoteAnchors.removeWhere((id, _) => !byId.containsKey(id));
              final clientName = widget.data.client(widget.chat.userId).name;
              // A file that just arrived is not also shown as uploading.
              final arrived = {for (final message in messages) message.id};
              final uploading = [
                for (final file in _uploading)
                  if (!arrived.contains(_uploads[file]?.id)) file,
              ];
              return NotificationListener<ScrollMetricsNotification>(
                onNotification: _onGrow,
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(20),
                    itemCount:
                        messages.length +
                        uploading.length +
                        (widget.chat.clientTyping ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i >= messages.length &&
                          i < messages.length + uploading.length) {
                        final file = uploading[i - messages.length];
                        final local = MessageAttachment(
                          id: 'local-${file.hashCode}',
                          name: file.name,
                          mime: file.mime,
                          size: file.bytes.length,
                          parts: 1,
                          isImage: file.isImage,
                        );
                        return _Bubble(
                          text: '',
                          fromTeam: true,
                          time: 'Sending',
                          attachment: local,
                          load: () async => file.bytes,
                          pending: true,
                          progress: _uploadOf(file).progress,
                        );
                      }
                      if (i == messages.length + uploading.length) {
                        return const _Bubble(
                          text: 'Typing...',
                          fromTeam: false,
                          time: '',
                          faded: true,
                        );
                      }
                      final message = messages[i];
                      final offerId = message.offerId;
                      if (offerId != null) {
                        final offer = widget.data.offer(offerId);
                        return Align(
                          key: _quoteAnchors.putIfAbsent(
                            message.id,
                            GlobalKey.new,
                          ),
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (offer == null)
                                  _Bubble(
                                    text: message.text,
                                    fromTeam: true,
                                    time: timeAgo(message.at),
                                  )
                                else
                                  OfferCard(
                                    offer: offer,
                                    actions: [
                                      OutlinedButton(
                                        key: ValueKey('withdraw-${offer.id}'),
                                        onPressed: () => _withdraw(offer),
                                        child: const Text('Withdraw offer'),
                                      ),
                                    ],
                                  ),
                                _options(message),
                                const SizedBox(height: 4),
                                Text(
                                  'ClicksOne Team · ${timeAgo(message.at)}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: ClicksoneColors.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      final attachment = message.attachment;
                      final (body, quote) = CsrReplyQuote.display(
                        message,
                        messages,
                        i,
                        byId,
                        clientName,
                      );
                      final originalIndex = indices[quote?.originalId];
                      return KeyedSubtree(
                        key: _quoteAnchors.putIfAbsent(
                          message.id,
                          GlobalKey.new,
                        ),
                        child: _Bubble(
                          key: ValueKey('csr-message-${message.id}'),
                          text: body,
                          quote: quote == null
                              ? null
                              : ReplyInset(
                                  quote,
                                  outgoing: message.fromTeam,
                                  onOpen:
                                      originalIndex == null ||
                                          originalIndex == i
                                      ? null
                                      : () => _openQuote(
                                          quote.originalId!,
                                          i,
                                          originalIndex,
                                        ),
                                ),
                          fromTeam: message.fromTeam,
                          time: message.edited && !message.deleted
                              ? 'Edited · ${timeAgo(message.at)}'
                              : timeAgo(message.at),
                          options: message.deleted ? null : _options(message),
                          reactions: message.reactions,
                          myId: widget.repository.memberId,
                          onReact: message.deleted
                              ? null
                              : (emoji) => _react(message.id, emoji),
                          attachment: attachment,
                          load: attachment == null
                              ? null
                              : () => widget.repository.attachmentBytes(
                                  widget.chat.id,
                                  attachment,
                                ),
                        ),
                      );
                    },
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_staged.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: AttachmentTray(
                    files: _staged,
                    onRemove: (i) => setState(() => _staged.removeAt(i)),
                    onAdd: _staged.length < maxPickedAttachments && !_sending
                        ? _attach
                        : null,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              TextField(
                key: const ValueKey('reply-field'),
                controller: _text,
                focusNode: _focus,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onChanged: (text) {
                  if (text.trim().isEmpty) return;
                  unawaited(widget.repository.typing(widget.chat.id));
                },
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: _staged.isEmpty
                      ? 'Reply as ClicksOne Team'
                      : 'Add a message or click Send',
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('reply-attach'),
                    tooltip: 'Attach photos or files',
                    onPressed: _sending ? null : _attach,
                    icon: const Icon(
                      Icons.attach_file,
                      color: ClicksoneColors.purple,
                    ),
                  ),
                  Builder(
                    builder: (anchor) => IconButton(
                      key: const ValueKey('reply-emoji'),
                      tooltip: 'Emoji',
                      onPressed: () => _emoji(anchor),
                      icon: const Icon(
                        Icons.emoji_emotions_outlined,
                        color: ClicksoneColors.purple,
                      ),
                    ),
                  ),
                  Builder(
                    builder: (anchor) => IconButton(
                      key: const ValueKey('reply-quick'),
                      tooltip: 'Quick replies',
                      onPressed: () => _quickReply(anchor),
                      icon: const Icon(
                        Icons.bolt_outlined,
                        color: ClicksoneColors.purple,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (MediaQuery.sizeOf(context).width < 520)
                    IconButton(
                      key: const ValueKey('create-offer'),
                      tooltip: 'Create an offer',
                      onPressed: _createOffer,
                      icon: const Icon(
                        Icons.local_offer_outlined,
                        color: ClicksoneColors.purple,
                      ),
                    )
                  else
                    OutlinedButton.icon(
                      key: const ValueKey('create-offer'),
                      onPressed: _createOffer,
                      icon: const Icon(Icons.local_offer_outlined, size: 18),
                      label: const Text('Create an offer'),
                    ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    key: const ValueKey('reply-send'),
                    tooltip: 'Send',
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.fromTeam,
    required this.time,
    this.faded = false,
    this.attachment,
    this.load,
    this.pending = false,
    this.progress,
    this.reactions = const {},
    this.myId,
    this.options,
    this.quote,
    this.onReact,
    super.key,
  });

  final Widget? options;
  final Widget? quote;

  /// Emoji reactions by user id, and this team member's id.
  final Map<String, String> reactions;
  final String? myId;

  /// Sets this team member's reaction (null removes it).
  final ValueChanged<String?>? onReact;

  void _openMenu(BuildContext anchor) {
    final react = onReact;
    if (react == null) return;
    final file = attachment;
    final loader = load;
    showReactionMenu(
      anchor,
      current: reactions[myId],
      onPick: react,
      actions: file == null || loader == null
          ? const []
          : attachmentMenuActions(anchor, file, loader),
    );
  }

  final String text;
  final bool fromTeam;
  final String time;
  final bool faded;

  /// A photo or file in the message, and how to get its bytes.
  final MessageAttachment? attachment;
  final AttachmentLoader? load;

  /// Still uploading, and how much is done.
  final bool pending;
  final ValueListenable<double>? progress;

  Widget? _attachmentView(VoidCallback? onLongPress) {
    final file = attachment;
    final loader = load;
    if (file == null) return null;
    if (loader == null) {
      return Text(
        file.fallbackText,
        style: TextStyle(color: fromTeam ? Colors.white : ClicksoneColors.text),
      );
    }
    return file.isImage
        ? ChatPhoto(
            key: ValueKey('csr-photo-${file.id}'),
            attachment: file,
            load: loader,
            pending: pending,
            progress: progress,
            onLongPress: onLongPress,
          )
        : ChatFileCard(
            key: ValueKey('csr-file-${file.id}'),
            attachment: file,
            load: loader,
            mine: fromTeam,
            pending: pending,
            progress: progress,
            onLongPress: onLongPress,
          );
  }

  /// A photo stands on its own: no bubble color, frame or padding.
  bool get _isPhoto =>
      attachment != null && attachment!.isImage && load != null;

  Widget _photoMessage(BuildContext anchor) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: chatPhotoMaxWidth),
    child: Column(
      crossAxisAlignment: fromTeam
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        ?_attachmentView(onReact == null ? null : () => _openMenu(anchor)),
        if (text.isNotEmpty || quote != null) ...[
          const SizedBox(height: 4),
          _box(anchor),
        ],
        if (time.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Text(
              fromTeam ? 'ClicksOne Team · $time' : time,
              style: const TextStyle(
                fontSize: 11,
                color: ClicksoneColors.mutedText,
              ),
            ),
          ),
      ],
    ),
  );

  /// The colored bubble around text and files.
  Widget _box(BuildContext anchor) => Container(
    key: quote == null ? null : const ValueKey('csr-reply-bubble'),
    constraints: quote == null
        ? const BoxConstraints(maxWidth: 460)
        : const BoxConstraints(minWidth: 204, maxWidth: 370),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
    decoration: BoxDecoration(
      color: fromTeam ? ClicksoneColors.purple : Colors.white,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
        bottomLeft: Radius.circular(fromTeam ? 16 : 4),
        bottomRight: Radius.circular(fromTeam ? 4 : 16),
      ),
      border: fromTeam ? null : Border.all(color: const Color(0xFFEDE8F8)),
    ),
    child: Column(
      crossAxisAlignment: quote == null
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (quote case final inset?) ...[inset, const SizedBox(height: 7)],
        if (!_isPhoto) ...[
          ?_attachmentView(onReact == null ? null : () => _openMenu(anchor)),
          if (attachment != null && text.isNotEmpty) const SizedBox(height: 6),
        ],
        if (text.isNotEmpty || attachment == null)
          Text(
            text,
            style: TextStyle(
              color: fromTeam
                  ? Colors.white
                  : (faded ? ClicksoneColors.mutedText : ClicksoneColors.text),
              fontStyle: faded ? FontStyle.italic : null,
            ),
          ),
        if (time.isNotEmpty && !_isPhoto) ...[
          if (quote != null) const SizedBox(height: 3),
          Align(
            alignment: fromTeam || quote == null
                ? Alignment.centerRight
                : Alignment.centerLeft,
            widthFactor: 1,
            child: Text(
              fromTeam ? 'ClicksOne Team · $time' : time,
              style: TextStyle(
                fontSize: 10,
                color: fromTeam
                    ? Colors.white.withValues(alpha: 0.7)
                    : ClicksoneColors.mutedText,
              ),
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bubble = Builder(
      builder: (anchor) => GestureDetector(
        onLongPress: onReact == null ? null : () => _openMenu(anchor),
        child: _isPhoto ? _photoMessage(anchor) : _box(anchor),
      ),
    );
    // A small react button beside each message, for mouse users.
    final reactButton = onReact == null
        ? null
        : Builder(
            builder: (anchor) => IconButton(
              key: key is ValueKey<String>
                  ? ValueKey('react-${(key! as ValueKey<String>).value}')
                  : null,
              tooltip: 'React',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              color: ClicksoneColors.mutedText,
              onPressed: () => _openMenu(anchor),
              icon: const Icon(Icons.add_reaction_outlined),
            ),
          );
    return Align(
      alignment: fromTeam ? Alignment.centerRight : Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - t)),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: fromTeam
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (fromTeam) ?options,
                  if (fromTeam) ?reactButton,
                  Flexible(child: bubble),
                  if (!fromTeam) ?reactButton,
                  if (!fromTeam) ?options,
                ],
              ),
              if (reactions.isNotEmpty)
                Transform.translate(
                  offset: const Offset(0, -4),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: fromTeam ? 0 : 10,
                      right: fromTeam ? 10 : 0,
                    ),
                    child: Builder(
                      builder: (anchor) => ReactionChips(
                        reactions: reactions,
                        myId: myId,
                        onTap: onReact == null ? null : () => _openMenu(anchor),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picks one of the client's chats (one per order) in the chat header.
class _ChatSwitcher extends StatelessWidget {
  const _ChatSwitcher({
    required this.chats,
    required this.data,
    required this.current,
    required this.onSwitch,
  });

  final List<CsrConversation> chats;
  final CsrData data;
  final CsrConversation current;
  final ValueChanged<String> onSwitch;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    key: const ValueKey('chat-switcher'),
    tooltip: 'Switch chat',
    onSelected: onSwitch,
    itemBuilder: (context) => [
      for (final chat in chats)
        PopupMenuItem(
          value: chat.id,
          child: Row(
            children: [
              Expanded(child: Text(chat.title)),
              if (chat.unreadForTeam > 0)
                Badge(label: Text('${chat.unreadForTeam}')),
              if (chat.id == current.id) const Icon(Icons.check, size: 18),
            ],
          ),
        ),
    ],
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            '${current.title} · ${chats.length} chats',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: ClicksoneColors.mutedText,
              fontSize: 12,
            ),
          ),
        ),
        const Icon(
          Icons.expand_more,
          size: 16,
          color: ClicksoneColors.mutedText,
        ),
      ],
    ),
  );
}
