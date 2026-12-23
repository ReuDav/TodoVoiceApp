import 'package:flutter_test/flutter_test.dart';
import 'package:hangteendo/models/todo_item.dart';
import 'package:hangteendo/parser/hu_parser.dart';

void main() {
  final parser = HuTodoParser();
  // 2026-12-23 szerda
  final now = DateTime(2026, 12, 23, 10);

  group('ismétlődés', () {
    test('minden hétfőn 18-kor edzés', () {
      final p = parser.parse('minden hétfőn 18-kor edzés', now: now);
      expect(p.recurrence?.freq, 'weekly');
      expect(p.recurrence?.weekday, DateTime.monday);
      expect(p.when.weekday, DateTime.monday);
      expect(p.when.hour, 18);
      expect(p.title.toLowerCase(), contains('edzés'));
      expect(p.title.toLowerCase(), isNot(contains('hétfő')));
    });
    test('naponta', () {
      final p = parser.parse('naponta reggel 8-kor gyógyszer', now: now);
      expect(p.recurrence?.freq, 'daily');
      expect(p.when.hour, 8);
    });
    test('minden nap', () {
      final p = parser.parse('minden nap este 9-kor olvasás', now: now);
      expect(p.recurrence?.freq, 'daily');
    });
    test('hetente', () {
      final p = parser.parse('hetente pénteken bevásárlás', now: now);
      expect(p.recurrence?.freq, 'weekly');
    });
    test('havonta 1-jén', () {
      final p = parser.parse('havonta 1-jén lakbér', now: now);
      expect(p.recurrence?.freq, 'monthly');
      expect(p.recurrence?.monthDay, 1);
      expect(p.when.day, 1);
      expect(p.when.month, 1); // következő hónap
    });
    test('minden második kedden', () {
      final p = parser.parse('minden második kedden 17-kor jóga', now: now);
      expect(p.recurrence?.interval, 2);
      expect(p.recurrence?.weekday, DateTime.tuesday);
      expect(p.when.weekday, DateTime.tuesday);
    });
    test('nextAfter és RRULE', () {
      const r = RecurrenceRule(freq: 'weekly', interval: 2, weekday: 2);
      expect(r.rrule, 'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=TU');
      final next = r.nextAfter(DateTime(2026, 12, 29, 17)); // kedd
      expect(next, DateTime(2027, 1, 12, 17));
      const m = RecurrenceRule(freq: 'monthly', monthDay: 31);
      expect(m.nextAfter(DateTime(2026, 1, 31, 9)), DateTime(2026, 2, 28, 9));
    });
  });

  group('emlékeztető', () {
    test('szólj fél órával előtte', () {
      final p = parser.parse(
          'holnap 15 órakor fogorvos, szólj fél órával előtte',
          now: now);
      expect(p.reminders, [30]);
      expect(p.when.hour, 15);
      expect(p.title.toLowerCase(), isNot(contains('fél')));
    });
    test('10 perccel előtte', () {
      final p = parser.parse('ma 18-kor vacsora, emlékeztess 10 perccel előtte',
          now: now);
      expect(p.reminders, [10]);
    });
    test('alap emlékeztetők', () {
      final p = parser.parse('holnap 10-kor meeting', now: now);
      expect(p.reminders, ReminderOptions.defaults);
    });
  });

  group('prioritás és címke', () {
    test('fontos:', () {
      final p = parser.parse('fontos: holnap 9-kor szerződés aláírás', now: now);
      expect(p.priority, TodoPriority.high);
      expect(p.title.toLowerCase(), isNot(contains('fontos')));
    });
    test('sürgős + munka címke', () {
      final p = parser.parse('munka: sürgős holnap 9-kor prezentáció', now: now);
      expect(p.priority, TodoPriority.high);
      expect(p.tags, contains('munka'));
    });
    test('#otthon címke', () {
      final p = parser.parse('holnap takarítás #otthon', now: now);
      expect(p.tags, contains('otthon'));
    });
  });

  group('geofence', () {
    test('amikor hazaérek', () {
      final p = parser.parse('amikor hazaérek, locsold a növényeket', now: now);
      expect(p.geofence, isTrue);
      expect(p.location, 'Otthon');
    });
  });

  group('modell', () {
    test('JSON körbejárás új mezőkkel', () {
      final item = TodoItem(
        id: '1',
        title: 'Edzés',
        when: DateTime(2026, 12, 28, 18),
        recurrence: const RecurrenceRule(freq: 'weekly', weekday: 1),
        reminders: const [30, 10],
        priority: TodoPriority.high,
        tags: const ['sport'],
        audioPath: '/tmp/a.wav',
        geofence: true,
      );
      final back = TodoItem.fromJson(item.toJson());
      expect(back.recurrence, item.recurrence);
      expect(back.reminders, [30, 10]);
      expect(back.priority, TodoPriority.high);
      expect(back.tags, ['sport']);
      expect(back.audioPath, '/tmp/a.wav');
      expect(back.geofence, isTrue);
    });
    test('régi JSON is betöltődik', () {
      final back = TodoItem.fromJson({
        'id': '1',
        'title': 'Régi',
        'when': '2026-12-24T15:00:00.000',
      });
      expect(back.reminders, ReminderOptions.defaults);
      expect(back.priority, TodoPriority.normal);
    });
    test('rendezés: fontos elöl aznap', () {
      final a = TodoItem(
          id: 'a', title: 'A', when: DateTime(2026, 12, 24, 9));
      final b = TodoItem(
          id: 'b',
          title: 'B',
          when: DateTime(2026, 12, 24, 18),
          priority: TodoPriority.high);
      final list = [a, b]..sort(TodoItem.compareForList);
      expect(list.first.id, 'b');
    });
  });
}
