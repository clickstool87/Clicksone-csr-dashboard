// Each Firestore stream has its own initial snapshot. Ignore existing notices,
// repeated snapshots and profile / read-receipt changes.
class AlertFeed {
  final _seen = <String, Set<String>>{};
  bool update(String source, Iterable<String> keys) {
    final initial = !_seen.containsKey(source);
    final seen = _seen.putIfAbsent(source, () => <String>{});
    var changed = false;
    for (final key in keys) {
      if (seen.add(key)) changed = true;
    }
    while (seen.length > 4096) {
      seen.remove(seen.first);
    }
    return !initial && changed;
  }
}
