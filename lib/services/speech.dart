import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Hangfelismerés magyarul (hu_HU).
///
/// Az első gombnyomás azonnali leállásának oka az volt, hogy az offline
/// (onDevice) mód nyelvi csomag hiányában azonnal hibával zárult, és a
/// hiba + „done/notListening” státusz egyszerre érkezve leállította a
/// UI-t, miközben az online újrapróbálás még indult (a cancel pedig a
/// frissen indított online munkamenetet is megölhette).
///
/// Javítás:
/// - az initialize/engedély már az app indulásakor lefut ([init]),
/// - ha az offline mód egyszer eredmény nélkül hibázott, megjegyezzük
///   (SharedPreferences), és legközelebb eleve online indulunk,
/// - generáció-számláló szűri a régi munkamenet késői státuszait/hibáit,
/// - a köztes „done/notListening” nem jut ki a UI-ra fallback közben,
/// - a felvétel 60 mp-ig, illetve ~4 mp csendig tart, vagy amíg a
///   felhasználó a stop gombbal le nem állítja; a részleges eredmény
///   folyamatosan érkezik.
class SpeechService {
  static const _prefPreferOnline = 'speech_prefer_online';

  final SpeechToText _speech = SpeechToText();
  bool _available = false;
  bool _preferOnline = false;
  Future<bool>? _initFuture;

  void Function(String text, bool isFinal)? _onResult;
  void Function(String message)? _onError;
  void Function(String status)? _onStatus;

  int _generation = 0;
  bool _sessionActive = false;
  bool _fallbackInProgress = false;
  bool _triedOnlineFallback = false;
  bool _gotAnyText = false;
  bool _deliveredFinal = false;
  bool _stopRequested = false;
  String _partial = '';
  Timer? _stopTimer;

  bool get isListening => _sessionActive || _speech.isListening;
  bool get isAvailable => _available;

  /// Előre inicializálás (engedélykérés is itt történik), hogy az első
  /// gombnyomásra már kész legyen a felismerő.
  Future<bool> init() {
    return _initFuture ??= _init();
  }

  Future<bool> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _preferOnline = prefs.getBool(_prefPreferOnline) ?? false;
    _available = await _speech.initialize(
      onError: _handleError,
      onStatus: _handleStatus,
    );
    if (!_available) _initFuture = null; // később újra próbálható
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
    _generation++;
    _sessionActive = true;
    _fallbackInProgress = false;
    _triedOnlineFallback = _preferOnline;
    _gotAnyText = false;
    _deliveredFinal = false;
    _stopRequested = false;
    _partial = '';
    _stopTimer?.cancel();
    if (!_available) {
      final ok = await init();
      if (!ok) {
        _sessionActive = false;
        throw StateError('A hangfelismerés nem érhető el ezen az eszközön. '
            'Ellenőrizd a mikrofonengedélyt, vagy írd be a teendőt.');
      }
    }
    await _start(onDevice: !_preferOnline, generation: _generation);
  }

  Future<void> _start({required bool onDevice, required int generation}) async {
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: 'hu_HU',
        onDevice: onDevice,
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 4),
      ),
      onResult: (SpeechRecognitionResult r) {
        if (generation != _generation || _deliveredFinal) return;
        final words = r.recognizedWords.trim();
        if (words.isNotEmpty) {
          _gotAnyText = true;
          _partial = r.recognizedWords;
        }
        if (r.finalResult) {
          _deliverFinal(_partial.isNotEmpty ? _partial : r.recognizedWords);
        } else if (words.isNotEmpty) {
          _onResult?.call(r.recognizedWords, false);
        }
      },
    );
  }

  void _deliverFinal(String text) {
    if (_deliveredFinal) return;
    _deliveredFinal = true;
    _sessionActive = false;
    _fallbackInProgress = false;
    _stopTimer?.cancel();
    _onStatus?.call('done');
    if (text.trim().isNotEmpty) {
      _onResult?.call(text, true);
    } else {
      _onError?.call('Nem hallottam érthető szöveget. Próbáld újra '
          'közelebbről, vagy írd be a teendőt.');
    }
  }

  Future<void> _retryOnline(int generation) async {
    if (_fallbackInProgress || _deliveredFinal || _stopRequested) return;
    _fallbackInProgress = true;
    _triedOnlineFallback = true;
    // Offline mód eredmény nélkül hibázott: legközelebb eleve online.
    _preferOnline = true;
    unawaited(SharedPreferences.getInstance()
        .then((p) => p.setBool(_prefPreferOnline, true)));
    try {
      await _speech.cancel();
      // A cancel késői státuszai ne öljék meg az új munkamenetet:
      // rövid szünet, és csak akkor indulunk, ha ez még az aktuális kör.
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (generation != _generation || _deliveredFinal || _stopRequested) {
        return;
      }
      _fallbackInProgress = false;
      await _start(onDevice: false, generation: generation);
    } catch (_) {
      if (generation != _generation) return;
      _fallbackInProgress = false;
      _sessionActive = false;
      _onError?.call(
          'A hangfelismerés nem indult el. Ellenőrizd a mikrofonengedélyt '
          'és az internetkapcsolatot, vagy írd be a teendőt.');
    }
  }

  void _handleError(SpeechRecognitionError error) {
    if (!_sessionActive || _deliveredFinal || _fallbackInProgress) return;
    final code = error.errorMsg;
    if (code.contains('permission')) {
      _sessionActive = false;
      _onError?.call('Nincs mikrofonengedély. Engedélyezd a mikrofont az app '
          'beállításaiban, vagy írd be a teendőt.');
      return;
    }
    // Offline mód eredmény nélkül hibázott: egyszer online újrapróbáljuk,
    // a UI közben végig „hallgat” állapotban marad.
    if (!_triedOnlineFallback && !_gotAnyText && !_stopRequested) {
      _retryOnline(_generation);
      return;
    }
    if (_partial.trim().isNotEmpty) {
      _deliverFinal(_partial);
      return;
    }
    _sessionActive = false;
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
    if (status == 'listening') {
      _onStatus?.call(status);
      return;
    }
    if (!_sessionActive || _deliveredFinal || _fallbackInProgress) return;
    if (status != 'done' && status != 'notListening') return;
    // Final eredmény nélkül zárult: a partial szöveget elemezzük.
    if (_partial.trim().isNotEmpty) {
      _deliverFinal(_partial);
      return;
    }
    if (!_triedOnlineFallback && !_gotAnyText && !_stopRequested) {
      _retryOnline(_generation);
      return;
    }
    if (_stopRequested) _deliverFinal(_partial);
  }

  /// Manuális leállítás: a felismert (részleges) szöveget finalként
  /// kézbesítjük, akkor is, ha a platform nem küld final eredményt.
  Future<void> stop() async {
    if (!_sessionActive) return;
    _stopRequested = true;
    await _speech.stop();
    _stopTimer?.cancel();
    _stopTimer = Timer(const Duration(milliseconds: 900), () {
      if (!_deliveredFinal) _deliverFinal(_partial);
    });
  }

  Future<void> cancel() async {
    _generation++;
    _sessionActive = false;
    _deliveredFinal = true;
    _stopTimer?.cancel();
    await _speech.cancel();
  }
}
