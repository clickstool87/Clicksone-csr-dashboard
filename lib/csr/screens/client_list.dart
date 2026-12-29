import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../data/csr_models.dart';
import 'csr_shell.dart';
import 'csr_widgets.dart';

/// The clients on the left: whoever wrote last at the top, with their last
/// message and how many are unread. Clients without a chat come after.
class ClientList extends StatefulWidget {
  const ClientList({
    required this.data,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final CsrData data;
  final String? selected;
  final void Function(String, String?) onSelect;

  @override
  State<ClientList> createState() => _ClientListState();
}

class _ClientListState extends State<ClientList> {
  String _search = '';
  bool _unreadOnly = false;
  bool _waiting = false;

  List<_Entry> get _entries {
    final data = widget.data;
    final latest = <String, CsrConversation>{};
    final unread = <String, int>{};
    for (final chat in data.conversations) {
      if (_waiting && !chat.needsReply) continue;
      final seen = latest[chat.userId];
      final at = chat.lastMessageAt ?? DateTime(2000);
      if (seen == null || (seen.lastMessageAt ?? DateTime(2000)).isBefore(at)) {
        latest[chat.userId] = chat;
      }
      unread[chat.userId] = (unread[chat.userId] ?? 0) + chat.unreadForTeam;
    }
    final query = _search.trim().toLowerCase();
    final entries = [
      for (final client in data.allClients)
        if ((!_waiting || latest.containsKey(client.uid)) &&
            (query.isEmpty ||
                '${client.name} ${client.email} ${latest[client.uid]?.lastMessage ?? ''}'
                    .toLowerCase()
                    .contains(query)) &&
            (!_unreadOnly || (unread[client.uid] ?? 0) > 0))
          _Entry(client, latest[client.uid], unread[client.uid] ?? 0),
    ];
    entries.sort((a, b) {
      final at = a.chat?.lastMessageAt;
      final bt = b.chat?.lastMessageAt;
      if (at == null && bt == null) {
        return a.client.name.toLowerCase().compareTo(
          b.client.name.toLowerCase(),
        );
      }
      if (at == null) return 1;
      if (bt == null) return -1;
      return bt.compareTo(at);
    });
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    final count = widget.data.conversations
        .where((c) => c.needsReply)
        .map((c) => c.userId)
        .toSet()
        .length;
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Clients',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                FilterChip(
                  key: const ValueKey('clients-unread'),
                  label: const Text('Unread'),
                  selected: _unreadOnly,
                  onSelected: (value) => setState(() {
                    _unreadOnly = value;
                    _waiting = false;
                  }),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: FilterChip(
                key: const ValueKey('clients-waiting'),
                label: Text('Needs Reply ($count)'),
                selected: _waiting,
                onSelected: (v) => setState(() {
                  _waiting = v;
                  _unreadOnly = false;
                }),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              key: const ValueKey('clients-search'),
              onChanged: (text) => setState(() => _search = text),
              decoration: const InputDecoration(
                hintText: 'Search clients or messages',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
            ),
          ),
          Expanded(
            child: entries.isEmpty
                ? EmptyNote(
                    _waiting
                        ? 'No matching clients need a reply.'
                        : 'No clients here.',
                  )
                : ListView.builder(
                    itemCount: entries.length,
                    itemBuilder: (context, i) => _ClientRow(
                      entry: entries[i],
                      selected: entries[i].client.uid == widget.selected,
                      onTap: () => widget.onSelect(
                        entries[i].client.uid,
                        _waiting ? entries[i].chat?.id : null,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Entry {
  const _Entry(this.client, this.chat, this.unread);

  final CsrClient client;
  final CsrConversation? chat;
  final int unread;
}

class _ClientRow extends StatelessWidget {
  const _ClientRow({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _Entry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final chat = entry.chat;
    final unread = entry.unread > 0;
    final preview = chat == null
        ? 'No messages yet'
        : chat.clientTyping
        ? 'Typing...'
        : '${chat.lastFromTeam ? 'You: ' : ''}${chat.lastMessage}';
    return Material(
      color: selected ? ClicksoneColors.purpleSoft : Colors.transparent,
      child: InkWell(
        key: ValueKey('client-${entry.client.uid}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Avatar(entry.client, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.client.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ),
                        if (chat != null)
                          Text(
                            timeAgo(chat.lastMessageAt),
                            style: const TextStyle(
                              color: ClicksoneColors.mutedText,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: chat?.clientTyping == true
                                  ? ClicksoneColors.purple
                                  : ClicksoneColors.mutedText,
                              fontWeight: unread ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Badge(label: Text('${entry.unread}')),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
