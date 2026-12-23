import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Hangfelismerés magyarul (hu_HU).
///
/// Először eszközön futó (offline) felismerést kérünk; ha az eszköz nem
/// támogatja, a rendszer alapértelmezett (jellemzően online) motorja fut.
/// Az offline elérhetőség eszköz- és nyelvi csomag függő — lásd README.
class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;

  bool get isListening => _speech.isListening;
  bool get isAvailable => _available;

  Future<bool> init() async {
    _available = await _speech.initialize(
      onError: (_) {},
      onStatus: (_) {},
    );
    return _available;
  }

  Future<bool> hasHungarian() async {
    final locales = await _speech.locales();
    return locales.any((l) => l.localeId.startsWith('hu'));
  }

  Future<void> listen({
    required void Function(String text, bool isFinal) onResult,
  }) async {
    if (!_available) {
      final ok = await init();
      if (!ok) throw StateError('A hangfelismerés nem érhető el.');
    }
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'hu_HU',
        onDevice: true,
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (SpeechRecognitionResult r) =>
          onResult(r.recognizedWords, r.finalResult),
    );
  }

  Future<void> stop() => _speech.stop();
  Future<void> cancel() => _speech.cancel();
}
