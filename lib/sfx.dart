import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short UI sounds synthesised into assets/sfx (see tool/gen_sfx.py).
///
/// Each effect gets its own preloaded player in normal media-player mode. (Android's
/// low-latency SoundPool mode silently drops bundled asset sounds on many phones.)
class Sfx {
  static bool enabled = true;

  static final Map<String, AudioPlayer> _players = {};
  static final _context = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build();

  static Future<AudioPlayer> _player(String name) async {
    final existing = _players[name];
    if (existing != null) return existing;
    final p = AudioPlayer(playerId: 'sfx_$name');
    await p.setAudioContext(_context);
    await p.setReleaseMode(ReleaseMode.stop);
    await p.setSource(AssetSource('sfx/$name.wav'));
    return _players[name] = p;
  }

  /// Load the common effects up front so the first tap isn't silent.
  static Future<void> warmUp() async {
    for (final n in ['check', 'undo', 'pop', 'goal', 'slip']) {
      try {
        await _player(n);
      } catch (e) {
        debugPrint('Sfx.warmUp($n) failed: $e');
      }
    }
  }

  static Future<void> play(String name) async {
    if (!enabled) return;
    try {
      final p = await _player(name);
      await p.stop();
      await p.setVolume(1);
      await p.seek(Duration.zero);
      await p.resume();
    } catch (e) {
      debugPrint('Sfx.play($name) failed: $e');
      _players.remove(name)?.dispose();
    }
  }
}
