class AlertPlayer {
  bool get muted => false;
  bool get ready => false;
  Future<bool> unlock() async => false;
  void play() {}
  void mute(bool value) {}
  void dispose() {}
}
