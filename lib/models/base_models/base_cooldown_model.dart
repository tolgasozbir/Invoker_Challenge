abstract class ICooldownModel {
  ///En uzun bekleme süresinden (Refresher Orb, 180 sn) uzun olmalı.
  static const _readyOffset = Duration(minutes: 5);

  DateTime lastPressedAt = DateTime.now().subtract(_readyOffset);
  bool onPressed(double currentMana);
  void resetCooldown() {
    lastPressedAt = DateTime.now().subtract(_readyOffset);
  }
  void startCooldown() {
    lastPressedAt = DateTime.now();
  }
}
