import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

enum SpeechEngine { whisper, system }

/// Beszédfelismerő motor beállítása (Whisper eszközön / rendszer).
class SpeechEngineSettings {
  static const _key = 'speech_engine';
  static Future<SpeechEngine> load() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key) == 'system'
        ? SpeechEngine.system
        : SpeechEngine.whisper;
  }

  static Future<void> save(SpeechEngine engine) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, engine.name);
  }
}

/// Whisper (whisper.cpp) eszközön, small többnyelvű modell.
/// Magyar+angol kevert beszéd: lang='auto' automatikus nyelvfelismeréssel.
/// A felvétel WAV fájlba megy (16 kHz mono), ez egyben hangjegyzet is.
class WhisperSpeechService {
  static const model = WhisperModel.small;

  final WhisperController _controller = WhisperController();
  final AudioRecorder _recorder = AudioRecorder();

  bool _recording = false;
  String? _currentPath;
  StreamSubscription<Amplitude>? _ampSub;
  Timer? _silenceTimer;
  Timer? _maxTimer;
  bool _heardSpeech = false;
  void Function()? _onSilenceStop;

  bool get isRecording => _recording;

  /// Modell mérete MB-ban a letöltési UI-hoz.
  static int get modelSizeMb => (model.sizeBytes / 1000000).round();

  Future<bool> isModelDownloaded() async {
    final path = await _controller.getPath(model);
    final file = File(path);
    return file.existsSync() && file.lengthSync() == model.sizeBytes;
  }

  /// Modell letöltése folyamatjelzővel (0–1). Hiba esetén kivételt dob,
  /// a hívó fallbacket ajánlhat (rendszer-felismerő).
  Future<void> downloadModel(void Function(double progress) onProgress) async {
    if (await isModelDownloaded()) {
      onProgress(1);
      return;
    }
    final path = await _controller.getPath(model);
    final tmp = File('$path.part');
    final client = http.Client();
    try {
      final request = http.Request('GET', model.modelUri);
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw HttpException('Letöltési hiba: ${response.statusCode}');
      }
      final sink = tmp.openWrite();
      var received = 0;
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress(received / model.sizeBytes);
      }
      await sink.close();
      if (tmp.lengthSync() != model.sizeBytes) {
        throw const HttpException('A letöltött modell mérete nem egyezik.');
      }
      await tmp.rename(path);
      onProgress(1);
    } catch (_) {
      if (tmp.existsSync()) tmp.deleteSync();
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Felvétel indítása. [onSilenceStop] akkor hívódik, ha beszéd után
  /// ~4 mp csend következik (a hívó ilyenkor stopAndTranscribe-ot hív).
  Future<void> startRecording({void Function()? onSilenceStop}) async {
    if (_recording) return;
    if (!await _recorder.hasPermission()) {
      throw StateError('Nincs mikrofonengedély. Engedélyezd a mikrofont '
          'az app beállításaiban, vagy írd be a teendőt.');
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/voice_notes');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _currentPath =
        '${dir.path}/jegyzet_${DateTime.now().millisecondsSinceEpoch}.wav';
    _onSilenceStop = onSilenceStop;
    _heardSpeech = false;
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
      ),
      path: _currentPath!,
    );
    _recording = true;
    // Csend-érzékelés amplitúdóból: -45 dBFS alatt csendnek vesszük.
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 200))
        .listen((amp) {
      if (!_recording) return;
      if (amp.current > -45) {
        _heardSpeech = true;
        _silenceTimer?.cancel();
        _silenceTimer = null;
      } else if (_heardSpeech && _silenceTimer == null) {
        _silenceTimer = Timer(const Duration(seconds: 4), () {
          if (_recording) _onSilenceStop?.call();
        });
      }
    });
    _maxTimer = Timer(const Duration(seconds: 60), () {
      if (_recording) _onSilenceStop?.call();
    });
  }

  /// Felvétel leállítása és átírás Whisperrel.
  /// Vissza: (szöveg, hangfájl útja). Folyamat: [onProgress] 0–100.
  Future<(String, String?)> stopAndTranscribe({
    void Function(int percent)? onProgress,
  }) async {
    _silenceTimer?.cancel();
    _maxTimer?.cancel();
    await _ampSub?.cancel();
    _recording = false;
    final path = await _recorder.stop() ?? _currentPath;
    if (path == null || !File(path).existsSync()) {
      throw StateError('A felvétel nem sikerült. Próbáld újra.');
    }
    if (!await isModelDownloaded()) {
      throw StateError('A Whisper modell még nincs letöltve.');
    }
    final result = await _controller.transcribe(
      model: model,
      audioPath: path,
      lang: 'auto',
      initialPrompt:
          'Teendő magyarul és angolul: holnap délután háromkor fogorvos '
          'Dunakeszin, minden hétfőn edzés, fontos, meeting tomorrow at '
          'three pm.',
      suppressNonSpeechTokens: true,
      keepModelLoaded: true,
      onProgress: onProgress,
    );
    final text = result?.transcription.text.trim() ?? '';
    if (text.isEmpty) {
      throw StateError('Nem hallottam érthető szöveget. Próbáld újra '
          'közelebbről, vagy írd be a teendőt.');
    }
    return (text, path);
  }

  Future<void> cancelRecording() async {
    _silenceTimer?.cancel();
    _maxTimer?.cancel();
    await _ampSub?.cancel();
    _recording = false;
    await _recorder.cancel();
  }

  void dispose() {
    _ampSub?.cancel();
    _recorder.dispose();
  }
}
