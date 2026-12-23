import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';

/// Kezdőképernyő-widgetek adatainak frissítése (kicsi/közepes/nagy).
/// A natív Kotlin providereken a HomeWidgetPreferences-ből olvasnak.
class WidgetSync {
  static const _providers = [
    'HangTeendoWidgetSmall',
    'HangTeendoWidgetMedium',
    'HangTeendoWidgetLarge',
  ];

  static Future<void> update(List<TodoItem> items) async {
    try {
      final now = DateTime.now();
      final upcoming = items
          .where((i) => !i.done && i.when.isAfter(now))
          .toList()
        ..sort(TodoItem.compareForList);
      final tf = DateFormat('HH:mm', 'hu_HU');
      final df = DateFormat('MMM d. HH:mm', 'hu_HU');

      final next = upcoming.isEmpty ? null : upcoming.first;
      await HomeWidget.saveWidgetData<String>(
          'next_time', next == null ? '—' : tf.format(next.when));
      await HomeWidget.saveWidgetData<String>(
          'next_title', next?.title ?? 'Nincs közelgő teendő');
      await HomeWidget.saveWidgetData<String>(
          'next_when', next == null ? '' : df.format(next.when));

      String line(TodoItem i) =>
          '${df.format(i.when)}  ${i.priority == TodoPriority.high ? '★ ' : ''}${i.title}';
      await HomeWidget.saveWidgetData<String>(
          'next3', upcoming.take(3).map(line).join('\n'));

      final today = upcoming
          .where((i) =>
              i.when.year == now.year &&
              i.when.month == now.month &&
              i.when.day == now.day)
          .toList();
      await HomeWidget.saveWidgetData<String>(
        'today_list',
        today.isEmpty
            ? 'Ma már nincs teendő.'
            : today.map((i) => '${tf.format(i.when)}  ${i.title}').join('\n'),
      );

      for (final name in _providers) {
        await HomeWidget.updateWidget(name: name, androidName: name);
      }
    } catch (_) {
      // Widget nélkül is működik az app; a hiba nem kritikus.
    }
  }
}
