// Procedural sound synthesis: every effect in Ludo Royale is generated here
// as a 16-bit mono WAV buffer at start-up. No audio files are bundled.

import 'dart:math' as math;
import 'dart:typed_data';

const int kSampleRate = 22050;

/// Wraps PCM samples (-1..1) in a WAV container.
Uint8List encodeWav(Float64List samples) {
  final n = samples.length;
  final bytes = ByteData(44 + n * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  bytes.setUint32(4, 36 + n * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, kSampleRate, Endian.little);
  bytes.setUint32(28, kSampleRate * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  str(36, 'data');
  bytes.setUint32(40, n * 2, Endian.little);
  for (var i = 0; i < n; i++) {
    final v = (samples[i].clamp(-1.0, 1.0) * 32000).round();
    bytes.setInt16(44 + i * 2, v, Endian.little);
  }
  return bytes.buffer.asUint8List();
}

class Synth {
  final math.Random _rng = math.Random(42);

  Float64List _buf(double seconds) =>
      Float64List((seconds * kSampleRate).round());

  double _noise() => _rng.nextDouble() * 2 - 1;

  /// Dice rattle: a dozen tiny clicks of filtered noise, spaced unevenly
  /// and slowing down as the die settles.
  Uint8List diceRoll() {
    final b = _buf(0.62);
    var t = 0.0;
    var gap = 0.025;
    while (t < 0.55) {
      final start = (t * kSampleRate).round();
      final pitch = 1800 + _rng.nextDouble() * 1600;
      final amp = 0.55 * (1 - t / 0.7);
      for (var i = 0; i < 500 && start + i < b.length; i++) {
        final x = i / kSampleRate;
        final env = math.exp(-x * 160);
        b[start + i] += amp *
            env *
            (0.6 * math.sin(2 * math.pi * pitch * x) + 0.4 * _noise());
      }
      t += gap * (0.6 + _rng.nextDouble() * 0.8);
      gap *= 1.18;
    }
    return encodeWav(b);
  }

  /// Hoofbeat: a "clip-clop" of two soft wooden knocks.
  Uint8List hoof() {
    final b = _buf(0.16);
    for (final (offset, f) in [(0.0, 420.0), (0.065, 340.0)]) {
      final s0 = (offset * kSampleRate).round();
      for (var i = 0; s0 + i < b.length; i++) {
        final x = i / kSampleRate;
        final env = math.exp(-x * 55);
        final freq = f * (1 - x * 2.5);
        b[s0 + i] += 0.5 *
            env *
            (math.sin(2 * math.pi * freq * x) +
                0.25 * _noise() * math.exp(-x * 200));
      }
    }
    return encodeWav(b);
  }

  /// Short cartoon neigh (vibrato sweep through a buzzy formant) followed
  /// by a thump, used when a horse is knocked out.
  Uint8List neighImpact() {
    final b = _buf(0.95);
    // Impact thump.
    for (var i = 0; i < b.length; i++) {
      final x = i / kSampleRate;
      final env = math.exp(-x * 18);
      b[i] += 0.7 * env * math.sin(2 * math.pi * (95 - 40 * x) * x) +
          0.3 * _noise() * math.exp(-x * 60);
    }
    // Neigh from 0.12 s.
    final s0 = (0.12 * kSampleRate).round();
    var phase = 0.0;
    final len = (0.75 * kSampleRate).round();
    for (var i = 0; i < len && s0 + i < b.length; i++) {
      final x = i / len;
      final f = 900 - 520 * x + 130 * math.sin(2 * math.pi * 13 * x * 0.75);
      phase += 2 * math.pi * f / kSampleRate;
      final env = math.sin(math.pi * math.min(1, x * 1.1)) * (1 - x * 0.5);
      // Bright sawtooth-ish tone with a little breath.
      final saw = 2 * ((phase / (2 * math.pi)) % 1) - 1;
      b[s0 + i] += 0.28 * env * (0.6 * saw + 0.4 * math.sin(phase * 2)) +
          0.04 * env * _noise();
    }
    return encodeWav(b);
  }

  /// Arrival chime: bell partials on a rising pair of notes.
  Uint8List chime() {
    final b = _buf(1.0);
    for (final (t0, f) in [(0.0, 1318.5), (0.09, 1975.5)]) {
      final s0 = (t0 * kSampleRate).round();
      for (var i = 0; s0 + i < b.length; i++) {
        final x = i / kSampleRate;
        final env = math.exp(-x * 4.5);
        b[s0 + i] += 0.22 *
            env *
            (math.sin(2 * math.pi * f * x) +
                0.45 * math.sin(2 * math.pi * f * 2.76 * x) * math.exp(-x * 6) +
                0.25 * math.sin(2 * math.pi * f * 5.4 * x) * math.exp(-x * 10));
      }
    }
    return encodeWav(b);
  }

  /// Victory fanfare: a bright little tune on a soft square wave.
  Uint8List victory() {
    const notes = [
      (523.25, 0.14),
      (659.25, 0.14),
      (783.99, 0.14),
      (1046.5, 0.32),
      (880.0, 0.14),
      (1046.5, 0.5),
    ];
    final total = notes.fold(0.0, (s, n) => s + n.$2) + 0.4;
    final b = _buf(total);
    var t = 0.0;
    for (final (f, d) in notes) {
      final s0 = (t * kSampleRate).round();
      final len = ((d + 0.35) * kSampleRate).round();
      for (var i = 0; i < len && s0 + i < b.length; i++) {
        final x = i / kSampleRate;
        final env = math.min(1, x * 80) * math.exp(-x * (3.0 / d) * 0.6);
        final sq = math.sin(2 * math.pi * f * x) >= 0 ? 1.0 : -1.0;
        b[s0 + i] +=
            0.12 * env * sq + 0.14 * env * math.sin(2 * math.pi * f * 2 * x);
      }
      t += d;
    }
    return encodeWav(b);
  }

  /// Soft UI tick.
  Uint8List tap() {
    final b = _buf(0.06);
    for (var i = 0; i < b.length; i++) {
      final x = i / kSampleRate;
      b[i] = 0.35 * math.exp(-x * 90) * math.sin(2 * math.pi * 880 * x);
    }
    return encodeWav(b);
  }

  /// Discreet button press: a short, soft "pop" with a quick pitch drop.
  Uint8List click() {
    final b = _buf(0.08);
    var phase = 0.0;
    for (var i = 0; i < b.length; i++) {
      final x = i / kSampleRate;
      final f = 620 - 260 * math.min(1.0, x / 0.05);
      phase += 2 * math.pi * f / kSampleRate;
      b[i] = 0.22 * math.min(1, x * 400) * math.exp(-x * 60) * math.sin(phase);
    }
    return encodeWav(b);
  }

  /// Bright little "ding" for the menu's main actions and the splash.
  Uint8List pop() {
    final b = _buf(0.22);
    for (var i = 0; i < b.length; i++) {
      final x = i / kSampleRate;
      final env = math.min(1, x * 300) * math.exp(-x * 14);
      b[i] = env *
          (0.16 * math.sin(2 * math.pi * 1046.5 * x) +
              0.08 * math.sin(2 * math.pi * 1568 * x));
    }
    return encodeWav(b);
  }
}
