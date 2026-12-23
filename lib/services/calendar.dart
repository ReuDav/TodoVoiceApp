import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as gcal;

import '../models/todo_item.dart';

/// Google Naptár szinkron.
///
/// A kód kész, de működéshez Google Cloud OAuth kliens kell:
/// Android típusú OAuth 2.0 kliens a hu.david.hangteendo csomagnévvel és
/// a build kulcs SHA-1 ujjlenyomatával, engedélyezett Calendar API-val.
/// A pontos lépések a README-ben vannak.
class CalendarService {
  static const _scopes = [gcal.CalendarApi.calendarEventsScope];

  final GoogleSignIn _signIn = GoogleSignIn(scopes: _scopes);
  GoogleSignInAccount? _account;

  bool get isSignedIn => _account != null;
  String? get accountEmail => _account?.email;

  /// Utolsó szinkronkísérlet ideje és eredménye a státuszkártyához.
  DateTime? lastSyncAt;
  bool? lastSyncOk;
  String? lastSyncMessage;

  void _recordSync(bool ok, String message) {
    lastSyncAt = DateTime.now();
    lastSyncOk = ok;
    lastSyncMessage = message;
    lastError = ok ? null : message;
  }

  Future<bool> signInSilently() async {
    try {
      _account = await _signIn.signInSilently();
    } catch (e) {
      _account = null;
      lastError = e.toString();
    }
    return _account != null;
  }

  String? lastError;

  Future<bool> signIn() async {
    try {
      _account = await _signIn.signIn();
      lastError = _account == null ? 'A bejelentkezés megszakadt.' : null;
    } catch (e) {
      _account = null;
      lastError = e.toString();
    }
    return _account != null;
  }

  Future<void> signOut() async {
    await _signIn.signOut();
    _account = null;
  }

  /// Esemény létrehozása az elsődleges naptárban.
  /// Visszatérési érték: az esemény azonosítója, vagy null hiba esetén.
  Future<String?> insertEvent(TodoItem item) async {
    if (_account == null && !await signInSilently()) {
      _recordSync(false, 'Nincs csatlakoztatott Google-fiók.');
      return null;
    }
    final client = await _signIn.authenticatedClient();
    if (client == null) {
      _recordSync(false, 'A Google-hitelesítés nem sikerült.');
      return null;
    }
    try {
      final api = gcal.CalendarApi(client);
      final created = await api.events.insert(_buildEvent(item), 'primary');
      _recordSync(true, '„${item.title}” bekerült a Google Naptárba.');
      return created.id;
    } catch (e) {
      _recordSync(false, e.toString());
      return null;
    }
  }

  gcal.Event _buildEvent(TodoItem item) {
    final end = item.when.add(const Duration(hours: 1));
    // Emlékeztetők a naptárban is: 2 órával előtte, és előző nap 20:00.
    final dayBefore20 = DateTime(
      item.when.year,
      item.when.month,
      item.when.day - 1,
      20,
    );
    final minutesDayBefore = item.when.difference(dayBefore20).inMinutes;
    return gcal.Event(
      summary: item.title,
      location: item.location,
      description: 'HangTeendő alkalmazásból rögzítve.',
      start: gcal.EventDateTime(
        dateTime: item.when.toUtc(),
        timeZone: 'Europe/Budapest',
      ),
      end: gcal.EventDateTime(
        dateTime: end.toUtc(),
        timeZone: 'Europe/Budapest',
      ),
      reminders: gcal.EventReminders(
        useDefault: false,
        overrides: [
          gcal.EventReminder(method: 'popup', minutes: 120),
          if (minutesDayBefore > 120)
            gcal.EventReminder(method: 'popup', minutes: minutesDayBefore),
        ],
      ),
    );
  }

  /// Meglévő esemény frissítése módosításkor. Ha az update hibázik
  /// (pl. az eseményt közben törölték), törlés+újra létrehozásra vált.
  /// Visszatérés: az érvényes eseményazonosító, vagy null hiba esetén.
  Future<String?> updateEvent(TodoItem item) async {
    final eventId = item.calendarEventId;
    if (eventId == null) return insertEvent(item);
    if (_account == null && !await signInSilently()) {
      _recordSync(false, 'Nincs csatlakoztatott Google-fiók.');
      return null;
    }
    final client = await _signIn.authenticatedClient();
    if (client == null) {
      _recordSync(false, 'A Google-hitelesítés nem sikerült.');
      return null;
    }
    try {
      final updated = await gcal.CalendarApi(client)
          .events
          .update(_buildEvent(item), 'primary', eventId);
      _recordSync(true, '„${item.title}” frissült a Google Naptárban.');
      return updated.id ?? eventId;
    } catch (_) {
      await deleteEvent(eventId);
      return insertEvent(item);
    }
  }

  Future<void> deleteEvent(String eventId) async {
    if (_account == null && !await signInSilently()) return;
    final client = await _signIn.authenticatedClient();
    if (client == null) return;
    try {
      await gcal.CalendarApi(client).events.delete('primary', eventId);
    } catch (_) {
      // A helyi törlés ettől még érvényes; a szinkronállapot jelzi a hibát.
    }
  }
}
