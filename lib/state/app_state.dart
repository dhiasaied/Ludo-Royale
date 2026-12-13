// App-wide services: settings, storage and sound, exposed through Provider.

import 'package:flutter/foundation.dart';

import '../audio/sound_service.dart';
import '../persistence/storage.dart';

class AppState extends ChangeNotifier {
  final Storage storage = Storage();
  final SoundService sound = SoundService();
  Settings settings = Settings();
  bool storageOk = true;

  Future<void> init() async {
    storageOk = await storage.init();
    settings = storage.loadSettings();
    _applySound();
    // Audio set-up must never block start-up (it can stall on some
    // platforms until the first user gesture).
    sound.init().timeout(const Duration(seconds: 5), onTimeout: () {});
    notifyListeners();
  }

  void _applySound() {
    sound
      ..soundOn = settings.sound
      ..hapticsOn = settings.haptics;
  }

  Future<void> update(void Function(Settings s) change) async {
    change(settings);
    _applySound();
    notifyListeners();
    await storage.saveSettings(settings);
  }

  bool get hasSavedGame => storage.hasSavedGame;

  /// True when the player asked for calmer animations.
  bool get reduceMotion => settings.reduceMotion;

  /// Discreet interface feedback for a button press: a soft click (or a
  /// brighter pop for main actions) plus a light haptic tick.
  void uiFeedback({bool primary = false}) {
    sound.play(primary ? Sfx.pop : Sfx.click, volume: primary ? 0.5 : 0.45);
    sound.haptic(HapticKind.light);
  }
}
