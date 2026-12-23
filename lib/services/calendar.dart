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

  Future<bool> signInSilently() async {
    try {
      _account = await _signIn.signInSilently();
    } catch (_) {
      _account = null;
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
    if (_account == null && !await signInSilently()) return null;
    final client = await _signIn.authenticatedClient();
    if (client == null) return null;
    try {
      final api = gcal.CalendarApi(client);
      final end = item.when.add(const Duration(hours: 1));
      // Emlékeztetők a naptárban is: 2 órával előtte, és előző nap 20:00.
      final dayBefore20 = DateTime(
        item.when.year,
        item.when.month,
        item.when.day - 1,
        20,
      );
      final minutesDayBefore = item.when.difference(dayBefore20).inMinutes;
      final event = gcal.Event(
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
              gcal.EventReminder(
                  method: 'popup', minutes: minutesDayBefore),
          ],
        ),
      );
      final created = await api.events.insert(event, 'primary');
      return created.id;
    } catch (_) {
      return null;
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
