import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

class AlertPlayer {
  web.AudioContext? _audio;
  bool _chimeQueued = false;
  bool get ready => _audio?.state == 'running';

  Timer? _timeout;
  Completer<bool>? _pending;
  bool _disposed = false;

  void _finish(Completer<bool> attempt, bool success) {
    // A late browser response must not complete a newer resume attempt.
    if (_pending != attempt) return;
    _timeout?.cancel();
    _timeout = null;
    _pending = null;
    attempt.complete(success);
    if (success && _chimeQueued) play();
  }

  Future<bool> unlock() async {
    if (_disposed) return false;
    final pending = _pending;
    if (pending != null) return pending.future;
    final attempt = _pending = Completer<bool>();
    try {
      final audio = _audio ??= web.AudioContext();
      if (ready) {
        _finish(attempt, true);
      } else {
        // Unlike Future.timeout, this timer can be cancelled at sign-out.
        _timeout = Timer(
          const Duration(seconds: 2),
          () => _finish(attempt, false),
        );
        unawaited(
          audio.resume().toDart.then<void>(
            (_) => _finish(attempt, ready),
            onError: (Object _) => _finish(attempt, false),
          ),
        );
      }
    } catch (_) {
      _finish(attempt, false);
    }
    return attempt.future;
  }

  double _last = -2;
  void play() {
    if (_disposed) return;
    if (!ready) {
      _chimeQueued = true;
      return;
    }
    _chimeQueued = false;
    final audio = _audio!;
    final now = audio.currentTime;
    if (now - _last < 1.1) return;
    _last = now;
    // Two bell strikes. Leave headroom for overlapping tails.
    for (final offset in [0.0, 0.42]) {
      final start = now + offset;
      for (final (hz, peak, decay) in [
        (988.0, 0.68, 0.95),
        (2015.0, 0.19, 0.52),
        (2840.0, 0.09, 0.25),
      ]) {
        final tone = audio.createOscillator();
        final envelope = audio.createGain();
        tone.frequency.value = hz;
        envelope.gain
          ..setValueAtTime(0, start)
          ..linearRampToValueAtTime(peak, start + 0.008)
          ..exponentialRampToValueAtTime(peak * 0.38, start + decay * 0.24)
          ..exponentialRampToValueAtTime(0.0001, start + decay);
        tone.connect(envelope);
        envelope.connect(audio.destination);
        tone.start(start);
        tone.stop(start + decay);
      }
    }
  }

  void dispose() {
    _disposed = true;
    _chimeQueued = false;
    final pending = _pending;
    if (pending != null) _finish(pending, false);
    _audio?.close();
    _audio = null;
  }
}
