import 'dart:convert';

import 'notice_storage.dart';

/// Hides events through a point in time without writing to their source records.
class NoticeDismissals {
  NoticeDismissals({required String projectId, required String accountId})
    : _key =
          'clicksone-csr-notices:${Uri.encodeComponent(projectId)}:'
          '${Uri.encodeComponent(accountId)}';

  final String _key;

  // Store event identifiers only. A later message in the same conversation
  // has a different timestamp and must still show up in the bell.
  final _opened = <String>{};
  String get _openedKey => '$_key:opened';

  void restoreOpened() {
    final raw = readNoticeCutoff(_openedKey);
    if (raw == null) return;
    final values = jsonDecode(raw);
    if (values is List) _opened.addAll(values.whereType<String>());
  }

  String _event(String id, DateTime at) => '$id:${at.microsecondsSinceEpoch}';

  bool wasOpened(String id, DateTime at) => _opened.contains(_event(id, at));

  void open(String id, DateTime at) {
    _opened.add(_event(id, at));
    try {
      restoreOpened();
      // Preserve insertion order even when another tab saved a full list.
      _opened.remove(_event(id, at));
      _opened.add(_event(id, at));
      while (_opened.length > 4096) {
        _opened.remove(_opened.first);
      }
      saveNoticeCutoff(_openedKey, jsonEncode(_opened.toList()));
    } catch (_) {
      // Private browsing can block persistence. Keep the in-memory receipt.
    }
  }

  DateTime? read() {
    final stored = readNoticeCutoff(_key);
    return stored == null ? null : DateTime.tryParse(stored);
  }

  DateTime clearThrough(DateTime cutoff) {
    final previous = read();
    if (previous != null && previous.isAfter(cutoff)) return previous;
    saveNoticeCutoff(_key, cutoff.toUtc().toIso8601String());
    return cutoff;
  }
}
