import 'notice_storage.dart';

/// Hides events through a point in time without writing to their source records.
class NoticeDismissals {
  NoticeDismissals({required String projectId, required String accountId})
    : _key =
          'clicksone-csr-notices:${Uri.encodeComponent(projectId)}:'
          '${Uri.encodeComponent(accountId)}';

  final String _key;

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
