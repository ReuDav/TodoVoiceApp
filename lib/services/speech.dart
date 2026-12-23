import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Hangfelismerés magyarul (hu_HU).
///
/// Először eszközön futó (offline) felismerést kérünk. Ha az nyelvi csomag
/// hiányában hibázik vagy eredmény nélkül zárul, egyszer automatikusan
/// újrapróbáljuk online (onDevice: false) módban. A hibák és állapotok
/// visszajutnak a UI-ra, nem halnak el csendben.
class SpeechService {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;

  void Function(String text, bool isFinal)? _onResult;
  void Function(String message)? _onError;
  void Function(String status)? _onStatus;

  bool _triedOnlineFallback = false;
  bool _gotAnyText = false;
  bool _deliveredFinal = false;
  bool _cancelled = false;
  String _partial = '';

  bool get isListening => _speech.isListening;
  bool get isAvailable => _available;

  Future<bool> init() async {
    _available = await _speech.initialize(
      onError: _handleError,
      onStatus: _handleStatus,
    );
    return _available;
  }

  Future<bool> hasHungarian() async {
    final locales = await _speech.locales();
    return locales.any((l) => l.localeId.startsWith('hu'));
  }

  Future<void> listen({
    required void Function(String text, bool isFinal) onResult,
    void Function(String message)? onError,
    void Function(String status)? onStatus,
  }) async {
    _onResult = onResult;
    _onError = onError;
    _onStatus = onStatus;
    _triedOnlineFallback = false;
    _gotAnyText = false;
    _deliveredFinal = false;
    _cancelled = false;
    _partial = '';
    if (!_available) {
      final ok = await init();
      if (!ok) {
        throw StateError('A hangfelismerés nem érhető el ezen az eszközön. '
            'Ellenőrizd a mikrofonengedélyt, vagy írd be a teendőt.');
      }
    }
    await _start(onDevice: true);
  }

  Future<void> _start({required bool onDevice}) async {
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'hu_HU',
        onDevice: onDevice,
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 3),
      ),
      onResult: (SpeechRecognitionResult r) {
        if (r.recognizedWords.trim().isNotEmpty) {
          _gotAnyText = true;
          _partial = r.recognizedWords;
        }
        if (r.finalResult) _deliveredFinal = true;
        _onResult?.call(r.recognizedWords, r.finalResult);
      },
    );
  }

  Future<void> _retryOnline() async {
    _triedOnlineFallback = true;
    try {
      await _speech.cancel();
      await _start(onDevice: false);
    } catch (_) {
      _onError?.call(
          'A hangfelismerés nem indult el. Ellenőrizd a mikrofonengedélyt '
          'és az internetkapcsolatot, vagy írd be a teendőt.');
    }
  }

  void _handleError(SpeechRecognitionError error) {
    if (_cancelled || _deliveredFinal) return;
    final code = error.errorMsg;
    if (code.contains('permission')) {
      _onError?.call('Nincs mikrofonengedély. Engedélyezd a mikrofont az app '
          'beállításaiban, vagy írd be a teendőt.');
      return;
    }
    // Offline mód eredmény nélkül hibázott: egyszer online újrapróbáljuk.
    if (!_triedOnlineFallback && !_gotAnyText) {
      _retryOnline();
      return;
    }
    if (_partial.trim().isNotEmpty) {
      _deliveredFinal = true;
      _onResult?.call(_partial, true);
      return;
    }
    _onError?.call(switch (code) {
      'error_no_match' ||
      'error_speech_timeout' =>
        'Nem hallottam érthető szöveget. Próbáld újra közelebbről, '
            'vagy írd be a teendőt.',
      'error_network' ||
      'error_network_timeout' =>
        'Hálózati hiba a hangfelismerés közben. Ellenőrizd az '
            'internetkapcsolatot, vagy írd be a teendőt.',
      _ => 'Hangfelismerési hiba ($code). Próbáld újra, '
          'vagy írd be a teendőt.',
    });
  }

  void _handleStatus(String status) {
    _onStatus?.call(status);
    if (_cancelled || _deliveredFinal) return;
    if (status != 'done' && status != 'notListening') return;
    // Final eredmény nélkül zárult: a partial szöveget elemezzük.
    if (_partial.trim().isNotEmpty) {
      _deliveredFinal = true;
      _onResult?.call(_partial, true);
      return;
    }
    if (!_triedOnlineFallback && !_gotAnyText) {
      _retryOnline();
    }
  }

  Future<void> stop() => _speech.stop();

  Future<void> cancel() async {
    _cancelled = true;
    await _speech.cancel();
  }
}
