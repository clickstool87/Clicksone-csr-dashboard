import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

class AlertPlayer {
  web.AudioContext? _audio;
  bool _muted = false;
  bool get muted => _muted;
  bool get ready => _audio?.state == 'running';
  AlertPlayer() {
    try {
      _muted = web.window.localStorage.getItem('csr.silent') == 'yes';
    } catch (_) {}
  }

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
  }

  Future<bool> unlock() async {
    if (_muted || _disposed) return false;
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

  void mute(bool value) {
    _muted = value;
    try {
      web.window.localStorage.setItem('csr.silent', value ? 'yes' : 'no');
    } catch (_) {}
  }

  double _last = -1;
  void play() {
    if (_muted || !ready) return;
    final audio = _audio!;
    final now = audio.currentTime;
    if (now - _last < 0.8) return;
    _last = now;
    // Bright double chime, with short attack and a smooth decay.
    for (final (offset, hz) in [(0.0, 880), (0.24, 1175)]) {
      final start = now + offset;
      final tone = audio.createOscillator();
      final envelope = audio.createGain();
      tone.frequency.value = hz.toDouble();
      envelope.gain
        ..setValueAtTime(0, start)
        ..linearRampToValueAtTime(0.62, start + 0.012)
        ..exponentialRampToValueAtTime(0.001, start + 0.58);
      tone.connect(envelope);
      envelope.connect(audio.destination);
      tone.start(start);
      tone.stop(start + 0.60);
    }
  }

  void dispose() {
    _disposed = true;
    final pending = _pending;
    if (pending != null) _finish(pending, false);
    _audio?.close();
    _audio = null;
  }
}
