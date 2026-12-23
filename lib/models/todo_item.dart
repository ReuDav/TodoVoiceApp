enum SyncState { localOnly, synced, syncFailed }

enum TodoPriority { normal, high }

/// Ismétlődési szabály. [freq]: daily | weekly | monthly.
class RecurrenceRule {
  final String freq;
  final int interval;
  final int? weekday;
  final int? monthDay;

  const RecurrenceRule({
    required this.freq,
    this.interval = 1,
    this.weekday,
    this.monthDay,
  });

  static const _weekdayNames = [
    'hétfőn', 'kedden', 'szerdán', 'csütörtökön', 'pénteken', 'szombaton',
    'vasárnap',
  ];

  String get label => switch (freq) {
        'daily' => interval == 1 ? 'Naponta' : '$interval naponta',
        'weekly' => interval == 1
            ? 'Minden ${_weekdayNames[(weekday ?? 1) - 1]}'
            : 'Minden $interval. ${_weekdayNames[(weekday ?? 1) - 1]}',
        'monthly' => interval == 1
            ? 'Havonta ${monthDay ?? 1}-jén'
            : '$interval havonta ${monthDay ?? 1}-jén',
        _ => 'Ismétlődő',
      };

  String get rrule {
    final byDay = weekday != null && freq == 'weekly'
        ? ';BYDAY=${['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'][weekday! - 1]}'
        : '';
    final byMonthDay =
        monthDay != null && freq == 'monthly' ? ';BYMONTHDAY=$monthDay' : '';
    return 'RRULE:FREQ=${freq.toUpperCase()};INTERVAL=$interval$byDay$byMonthDay';
  }

  DateTime nextAfter(DateTime from) {
    switch (freq) {
      case 'daily':
        return from.add(Duration(days: interval));
      case 'weekly':
        var d = from.add(Duration(days: 7 * interval));
        if (weekday != null) {
          while (d.weekday != weekday) {
            d = d.add(const Duration(days: 1));
          }
        }
        return d;
      case 'monthly':
        var year = from.year;
        var month = from.month + interval;
        while (month > 12) {
          month -= 12;
          year++;
        }
        final day = monthDay ?? from.day;
        final lastDay = DateTime(year, month + 1, 0).day;
        return DateTime(
            year, month, day > lastDay ? lastDay : day, from.hour, from.minute);
      default:
        return from.add(const Duration(days: 1));
    }
  }

  Map<String, dynamic> toJson() => {
        'freq': freq,
        'interval': interval,
        'weekday': weekday,
        'monthDay': monthDay,
      };

  factory RecurrenceRule.fromJson(Map<String, dynamic> j) => RecurrenceRule(
        freq: j['freq'] as String? ?? 'weekly',
        interval: j['interval'] as int? ?? 1,
        weekday: j['weekday'] as int?,
        monthDay: j['monthDay'] as int?,
      );

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule &&
      freq == other.freq &&
      interval == other.interval &&
      weekday == other.weekday &&
      monthDay == other.monthDay;

  @override
  int get hashCode => Object.hash(freq, interval, weekday, monthDay);
}

/// Emlékeztetők: percek az esemény előtt; -1 = előző nap 20:00.
class ReminderOptions {
  static const dayBeforeEvening = -1;
  static const defaults = [dayBeforeEvening, 120];
  static const choices = [1440, dayBeforeEvening, 120, 60, 30, 10, 0];

  static String label(int minutes) => switch (minutes) {
        1440 => '1 nappal előtte',
        dayBeforeEvening => 'Előző este 20:00',
        120 => '2 órával előtte',
        60 => '1 órával előtte',
        30 => '30 perccel előtte',
        10 => '10 perccel előtte',
        0 => 'Időpontban',
        _ => '$minutes perccel előtte',
      };

  static DateTime timeFor(DateTime when, int minutes) =>
      minutes == dayBeforeEvening
          ? DateTime(when.year, when.month, when.day - 1, 20)
          : when.subtract(Duration(minutes: minutes));
}

class TodoItem {
  final String id;
  final String title;
  final DateTime when;
  final String? location;
  final bool done;
  final SyncState syncState;
  final String? calendarEventId;
  final String originalText;
  final RecurrenceRule? recurrence;
  final List<int> reminders;
  final TodoPriority priority;
  final List<String> tags;
  final String? audioPath;
  final bool geofence;
  final double? geofenceLat;
  final double? geofenceLng;

  const TodoItem({
    required this.id,
    required this.title,
    required this.when,
    this.location,
    this.done = false,
    this.syncState = SyncState.localOnly,
    this.calendarEventId,
    this.originalText = '',
    this.recurrence,
    this.reminders = ReminderOptions.defaults,
    this.priority = TodoPriority.normal,
    this.tags = const [],
    this.audioPath,
    this.geofence = false,
    this.geofenceLat,
    this.geofenceLng,
  });

  static int compareForList(TodoItem a, TodoItem b) {
    final dayA = DateTime(a.when.year, a.when.month, a.when.day);
    final dayB = DateTime(b.when.year, b.when.month, b.when.day);
    final byDay = dayA.compareTo(dayB);
    if (byDay != 0) return byDay;
    final byPriority = b.priority.index.compareTo(a.priority.index);
    if (byPriority != 0) return byPriority;
    return a.when.compareTo(b.when);
  }

  TodoItem copyWith({
    String? title,
    DateTime? when,
    String? location,
    bool? done,
    SyncState? syncState,
    String? calendarEventId,
    RecurrenceRule? recurrence,
    bool clearRecurrence = false,
    List<int>? reminders,
    TodoPriority? priority,
    List<String>? tags,
    String? audioPath,
    bool? geofence,
    double? geofenceLat,
    double? geofenceLng,
  }) {
    return TodoItem(
      id: id,
      title: title ?? this.title,
      when: when ?? this.when,
      location: location ?? this.location,
      done: done ?? this.done,
      syncState: syncState ?? this.syncState,
      calendarEventId: calendarEventId ?? this.calendarEventId,
      originalText: originalText,
      recurrence: clearRecurrence ? null : (recurrence ?? this.recurrence),
      reminders: reminders ?? this.reminders,
      priority: priority ?? this.priority,
      tags: tags ?? this.tags,
      audioPath: audioPath ?? this.audioPath,
      geofence: geofence ?? this.geofence,
      geofenceLat: geofenceLat ?? this.geofenceLat,
      geofenceLng: geofenceLng ?? this.geofenceLng,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'when': when.toIso8601String(),
        'location': location,
        'done': done,
        'syncState': syncState.name,
        'calendarEventId': calendarEventId,
        'originalText': originalText,
        'recurrence': recurrence?.toJson(),
        'reminders': reminders,
        'priority': priority.name,
        'tags': tags,
        'audioPath': audioPath,
        'geofence': geofence,
        'geofenceLat': geofenceLat,
        'geofenceLng': geofenceLng,
      };

  factory TodoItem.fromJson(Map<String, dynamic> j) => TodoItem(
        id: j['id'] as String,
        title: j['title'] as String,
        when: DateTime.parse(j['when'] as String),
        location: j['location'] as String?,
        done: j['done'] as bool? ?? false,
        syncState: SyncState.values.firstWhere(
          (s) => s.name == j['syncState'],
          orElse: () => SyncState.localOnly,
        ),
        calendarEventId: j['calendarEventId'] as String?,
        originalText: j['originalText'] as String? ?? '',
        recurrence: j['recurrence'] == null
            ? null
            : RecurrenceRule.fromJson(j['recurrence'] as Map<String, dynamic>),
        reminders: (j['reminders'] as List<dynamic>?)
                ?.map((e) => e as int)
                .toList() ??
            ReminderOptions.defaults,
        priority: TodoPriority.values.firstWhere(
          (p) => p.name == j['priority'],
          orElse: () => TodoPriority.normal,
        ),
        tags:
            (j['tags'] as List<dynamic>?)?.map((e) => e as String).toList() ??
                const [],
        audioPath: j['audioPath'] as String?,
        geofence: j['geofence'] as bool? ?? false,
        geofenceLat: (j['geofenceLat'] as num?)?.toDouble(),
        geofenceLng: (j['geofenceLng'] as num?)?.toDouble(),
      );
}
