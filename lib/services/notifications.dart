import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/todo_item.dart';

/// Helyi emlékeztetők a teendőhöz beállított időpontokban (alap:
/// előző nap 20:00 és 2 órával előtte). Tartalmuk: mit és hol.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Budapest'));
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      const InitializationSettings(android: android),
    );
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.requestExactAlarmsPermission();
    _ready = true;
  }

  static const _slots = 8;
  int _idFor(String todoId, int slot) =>
      (todoId.hashCode & 0x0fffffff) * _slots + slot;

  Future<void> scheduleFor(TodoItem item) async {
    if (!_ready) await init();
    await cancelFor(item);
    if (item.done) return;
    final now = DateTime.now();
    final place = item.location != null ? ' Helyszín: ${item.location}.' : '';

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'hangteendo_emlekezteto',
        'Teendő-emlékeztetők',
        channelDescription: 'Értesítés a teendő előtt a beállított időben.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    final reminders = item.reminders.take(_slots).toList();
    for (var slot = 0; slot < reminders.length; slot++) {
      final minutes = reminders[slot];
      final at = ReminderOptions.timeFor(item.when, minutes);
      if (!at.isAfter(now)) continue;
      final title = minutes == ReminderOptions.dayBeforeEvening
          ? 'Holnap: ${item.title}'
          : '${ReminderOptions.label(minutes).replaceAll('előtte', 'múlva')}: ${item.title}';
      await _plugin.zonedSchedule(
        _idFor(item.id, slot),
        title,
        '${_hhmm(item.when)}-kor: ${item.title}.$place',
        tz.TZDateTime.from(at, tz.local),
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  /// Azonnali értesítés (pl. geofence-érkezéskor).
  Future<void> showNow(String title, String body) async {
    if (!_ready) await init();
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch & 0x7fffffff,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'hangteendo_emlekezteto',
          'Teendő-emlékeztetők',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  Future<void> cancelFor(TodoItem item) async {
    for (var slot = 0; slot < _slots; slot++) {
      await _plugin.cancel(_idFor(item.id, slot));
    }
  }

  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
