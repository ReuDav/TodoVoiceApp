import 'package:audioplayers/audioplayers.dart';

/// Hangjegyzet lejátszása (a Whisper-felvétel fájlja).
class AudioNotePlayer {
  static final AudioPlayer _player = AudioPlayer();
  static String? _playingPath;

  static Future<void> play(String path) async {
    if (_playingPath == path && _player.state == PlayerState.playing) {
      await _player.stop();
      _playingPath = null;
      return;
    }
    await _player.stop();
    _playingPath = path;
    await _player.play(DeviceFileSource(path));
  }
}
