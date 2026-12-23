enum SyncState { localOnly, synced, syncFailed }

class TodoItem {
  final String id;
  final String title;
  final DateTime when;
  final String? location;
  final bool done;
  final SyncState syncState;
  final String? calendarEventId;
  final String originalText;

  const TodoItem({
    required this.id,
    required this.title,
    required this.when,
    this.location,
    this.done = false,
    this.syncState = SyncState.localOnly,
    this.calendarEventId,
    this.originalText = '',
  });

  TodoItem copyWith({
    String? title,
    DateTime? when,
    String? location,
    bool? done,
    SyncState? syncState,
    String? calendarEventId,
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
      );
}
