// Local persistence: settings and the match in progress, stored with
// shared_preferences. Every call is guarded so a broken store never blocks
// play; failures are reported back to the caller.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/engine.dart';

class Settings {
  bool sound;
  bool haptics;
  bool autoSingleMove;
  bool turnTimer;

  /// Calmer interface: no splash, pulses, bounces or camera shake.
  bool reduceMotion;

  /// Chosen die look (index into the die styles).
  int diceStyle;

  /// Last names typed on the setup screen, per colour.
  List<String> names;

  Settings({
    this.sound = true,
    this.haptics = true,
    this.autoSingleMove = true,
    this.turnTimer = false,
    this.reduceMotion = false,
    this.diceStyle = 0,
    List<String>? names,
  }) : names = names ?? List.filled(4, '');

  Map<String, dynamic> toJson() => {
        'sound': sound,
        'haptics': haptics,
        'auto': autoSingleMove,
        'timer': turnTimer,
        'calm': reduceMotion,
        'dice': diceStyle,
        'names': names,
      };

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
        sound: j['sound'] as bool? ?? true,
        haptics: j['haptics'] as bool? ?? true,
        autoSingleMove: j['auto'] as bool? ?? true,
        turnTimer: j['timer'] as bool? ?? false,
        reduceMotion: j['calm'] as bool? ?? false,
        diceStyle: j['dice'] as int? ?? 0,
        names: [
          for (var i = 0; i < 4; i++)
            ((j['names'] as List?)?.elementAtOrNull(i) as String?) ?? '',
        ],
      );
}

/// Result of loading the saved match.
class LoadResult {
  final LudoEngine? engine;
  final bool corrupted;
  const LoadResult(this.engine, {this.corrupted = false});
}

class Storage {
  static const _kSettings = 'ludo_royale.settings';
  static const _kGame = 'ludo_royale.match';

  SharedPreferences? _prefs;

  Future<bool> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      return true;
    } catch (e) {
      debugPrint('Storage unavailable: $e');
      return false;
    }
  }

  Settings loadSettings() {
    try {
      final raw = _prefs?.getString(_kSettings);
      if (raw == null) return Settings();
      return Settings.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (e) {
      debugPrint('Settings unreadable, using defaults: $e');
      return Settings();
    }
  }

  Future<bool> saveSettings(Settings s) async {
    try {
      return await _prefs?.setString(_kSettings, jsonEncode(s.toJson())) ??
          false;
    } catch (e) {
      debugPrint('Settings save failed: $e');
      return false;
    }
  }

  bool get hasSavedGame {
    try {
      return _prefs?.containsKey(_kGame) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveGame(LudoEngine e) async {
    try {
      final prefs = _prefs;
      if (prefs == null) return false;
      return await prefs.setString(_kGame, jsonEncode(e.toJson()));
    } catch (err) {
      debugPrint('Match save failed: $err');
      return false;
    }
  }

  /// Loads the saved match; a corrupted save is deleted and reported.
  LoadResult loadGame() {
    final raw = _prefs?.getString(_kGame);
    if (raw == null) return const LoadResult(null);
    try {
      final e = LudoEngine.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map));
      if (e.phase == Phase.gameOver) {
        clearGame();
        return const LoadResult(null);
      }
      return LoadResult(e);
    } catch (err) {
      debugPrint('Saved match corrupted: $err');
      clearGame();
      return const LoadResult(null, corrupted: true);
    }
  }

  Future<void> clearGame() async {
    try {
      await _prefs?.remove(_kGame);
    } catch (e) {
      debugPrint('Could not clear save: $e');
    }
  }
}
