// Plays the synthesised effects through audioplayers, plus haptic feedback.

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'synth.dart';

enum Sfx { dice, hoof, capture, chime, victory, tap, click, pop }

class SoundService {
  bool soundOn = true;
  bool hapticsOn = true;

  final Map<Sfx, Uint8List> _bank = {};
  final List<AudioPlayer> _players = [];
  int _next = 0;
  bool _ready = false;

  /// Synthesises every sound once. Safe to call more than once.
  Future<void> init() async {
    if (_ready) return;
    final s = Synth();
    _bank[Sfx.dice] = s.diceRoll();
    _bank[Sfx.hoof] = s.hoof();
    _bank[Sfx.capture] = s.neighImpact();
    _bank[Sfx.chime] = s.chime();
    _bank[Sfx.victory] = s.victory();
    _bank[Sfx.tap] = s.tap();
    _bank[Sfx.click] = s.click();
    _bank[Sfx.pop] = s.pop();
    try {
      for (var i = 0; i < 6; i++) {
        final p = AudioPlayer();
        p.setReleaseMode(ReleaseMode.stop).catchError((_) {});
        _players.add(p);
      }
      _ready = true;
    } catch (e) {
      // Audio is optional: the game stays fully playable without it.
      debugPrint('Audio unavailable: $e');
    }
  }

  void play(Sfx sfx, {double volume = 1}) {
    if (!soundOn || !_ready || _players.isEmpty) return;
    final bytes = _bank[sfx];
    if (bytes == null) return;
    final p = _players[_next];
    _next = (_next + 1) % _players.length;
    p.stop().then((_) {
      return p.play(BytesSource(bytes, mimeType: 'audio/wav'), volume: volume);
    }).catchError((Object e) {
      debugPrint('Sound failed: $e');
    });
  }

  void haptic(HapticKind kind) {
    if (!hapticsOn) return;
    switch (kind) {
      case HapticKind.light:
        HapticFeedback.lightImpact();
        break;
      case HapticKind.medium:
        HapticFeedback.mediumImpact();
        break;
      case HapticKind.heavy:
        HapticFeedback.heavyImpact();
        break;
    }
  }

  Future<void> dispose() async {
    for (final p in _players) {
      await p.dispose();
    }
    _players.clear();
    _ready = false;
  }
}

enum HapticKind { light, medium, heavy }
