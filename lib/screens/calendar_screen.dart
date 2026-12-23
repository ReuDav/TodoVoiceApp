import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';
import '../theme.dart';

/// Hét/hónap áttekintés: a teendős napok jelölve, koppintásra a napi lista.
class CalendarScreen extends StatefulWidget {
  final List<TodoItem> items;
  final void Function(TodoItem item)? onTapItem;
  const CalendarScreen({super.key, required this.items, this.onTapItem});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  bool _monthView = true;
  late DateTime _anchor; // a megjelenített hónap/hét
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _anchor = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
  }

  List<TodoItem> _onDay(DateTime day) => widget.items
      .where((i) =>
          i.when.year == day.year &&
          i.when.month == day.month &&
          i.when.day == day.day)
      .toList()
    ..sort(TodoItem.compareForList);

  void _shift(int delta) {
    setState(() {
      _anchor = _monthView
          ? DateTime(_anchor.year, _anchor.month + delta)
          : _anchor.add(Duration(days: 7 * delta));
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = _monthView
        ? DateFormat('yyyy. MMMM', 'hu_HU').format(_anchor)
        : '${DateFormat('MMM d.', 'hu_HU').format(_weekStart)} – '
            '${DateFormat('MMM d.', 'hu_HU').format(_weekStart.add(const Duration(days: 6)))}';
    final selectedItems = _onDay(_selected);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Naptár'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Hét')),
                ButtonSegment(value: true, label: Text('Hónap')),
              ],
              selected: {_monthView},
              onSelectionChanged: (s) => setState(() {
                _monthView = s.first;
                _anchor = DateTime(_selected.year, _selected.month);
              }),
            ),
            const SizedBox(height: 16),
            Row(children: [
              IconButton(
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Előző',
              ),
              Expanded(
                child: Text(title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium),
              ),
              IconButton(
                onPressed: () => _shift(1),
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Következő',
              ),
            ]),
            const SizedBox(height: 8),
            _weekdayHeader(theme),
            const SizedBox(height: 4),
            if (_monthView) _monthGrid(theme) else _weekRow(theme),
            const SizedBox(height: 24),
            Text(
              DateFormat('MMMM d. (EEEE)', 'hu_HU').format(_selected),
              style: theme.textTheme.labelSmall,
            ),
            const SizedBox(height: 8),
            if (selectedItems.isEmpty)
              Text('Ezen a napon nincs teendő.',
                  style: theme.textTheme.bodyMedium)
            else
              for (final item in selectedItems)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: Text(
                      DateFormat('HH:mm', 'hu_HU').format(item.when),
                      style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()]),
                    ),
                    title: Text(
                      item.title,
                      style: item.done
                          ? const TextStyle(
                              decoration: TextDecoration.lineThrough,
                              color: AppTokens.danger)
                          : null,
                    ),
                    subtitle: item.location == null
                        ? null
                        : Text(item.location!,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: item.priority == TodoPriority.high
                        ? const Icon(Icons.star, size: 18)
                        : null,
                    onTap: () => widget.onTapItem?.call(item),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  DateTime get _weekStart {
    final base = _monthView ? _selected : _anchor;
    final day = DateTime(base.year, base.month, base.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  Widget _weekdayHeader(ThemeData theme) {
    const names = ['H', 'K', 'Sze', 'Cs', 'P', 'Szo', 'V'];
    return Row(
      children: [
        for (final n in names)
          Expanded(
            child: Text(n,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall),
          ),
      ],
    );
  }

  Widget _dayCell(ThemeData theme, DateTime day, {bool dimmed = false}) {
    final items = _onDay(day);
    final now = DateTime.now();
    final isToday =
        day.year == now.year && day.month == now.month && day.day == now.day;
    final isSelected = day == _selected;
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: () => setState(() => _selected = day),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          color: isSelected ? scheme.primaryContainer : null,
          borderRadius: BorderRadius.circular(12),
          border: isToday
              ? Border.all(color: scheme.primary, width: 1.5)
              : null,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(
            '${day.day}',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: dimmed ? scheme.onSurfaceVariant.withValues(alpha: 0.5) : null,
              fontWeight: isToday ? FontWeight.bold : null,
            ),
          ),
          const SizedBox(height: 2),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < items.length.clamp(0, 3); i++)
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: items[i].priority == TodoPriority.high
                      ? AppTokens.danger
                      : scheme.primary,
                ),
              ),
          ]),
        ]),
      ),
    );
  }

  Widget _weekRow(ThemeData theme) {
    final start = _weekStart;
    return Row(children: [
      for (var i = 0; i < 7; i++)
        Expanded(child: _dayCell(theme, start.add(Duration(days: i)))),
    ]);
  }

  Widget _monthGrid(ThemeData theme) {
    final first = DateTime(_anchor.year, _anchor.month, 1);
    final start = first.subtract(Duration(days: first.weekday - 1));
    return Column(children: [
      for (var week = 0; week < 6; week++)
        Row(children: [
          for (var dow = 0; dow < 7; dow++)
            Expanded(
              child: _dayCell(
                theme,
                start.add(Duration(days: week * 7 + dow)),
                dimmed:
                    start.add(Duration(days: week * 7 + dow)).month !=
                        _anchor.month,
              ),
            ),
        ]),
    ]);
  }
}
