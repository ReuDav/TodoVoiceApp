import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/todo_item.dart';

/// Helyi emlékeztetők: előző nap 20:00-kor és 2 órával az esemény előtt.
/// Tartalmuk: mit kell tennie és hol kell lennie.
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

  int _idFor(String todoId, int slot) =>
      (todoId.hashCode & 0x3fffffff) * 2 + slot;

  Future<void> scheduleFor(TodoItem item) async {
    if (!_ready) await init();
    await cancelFor(item);
    if (item.done) return;
    final now = DateTime.now();
    final place = item.location != null ? ' Helyszín: ${item.location}.' : '';

    final dayBefore = DateTime(
      item.when.year,
      item.when.month,
      item.when.day - 1,
      20,
      0,
    );
    final twoHoursBefore = item.when.subtract(const Duration(hours: 2));

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'hangteendo_emlekezteto',
        'Teendő-emlékeztetők',
        channelDescription:
            'Értesítés előző nap este és 2 órával a teendő előtt.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    if (dayBefore.isAfter(now)) {
      await _plugin.zonedSchedule(
        _idFor(item.id, 0),
        'Holnap: ${item.title}',
        'Holnap ${_hhmm(item.when)}-kor: ${item.title}.$place',
        tz.TZDateTime.from(dayBefore, tz.local),
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
    if (twoHoursBefore.isAfter(now)) {
      await _plugin.zonedSchedule(
        _idFor(item.id, 1),
        '2 óra múlva: ${item.title}',
        '${_hhmm(item.when)}-kor: ${item.title}.$place',
        tz.TZDateTime.from(twoHoursBefore, tz.local),
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> cancelFor(TodoItem item) async {
    await _plugin.cancel(_idFor(item.id, 0));
    await _plugin.cancel(_idFor(item.id, 1));
  }

  String _hhmm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
