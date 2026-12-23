import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';
import '../parser/hu_parser.dart';
import '../services/audio_note.dart';
import '../services/place_search.dart';
import '../widgets/motion.dart';

/// Megerősítő képernyő: a felismert mezők szerkeszthetők mentés előtt.
/// A bizonytalan mezőket jelöljük, nem rejtjük el.
class ConfirmScreen extends StatefulWidget {
  final ParsedTodo parsed;
  final String? audioPath;

  /// Szerkesztéskor a meglévő teendő: az id, kész állapot és a naptár-
  /// esemény azonosítója megmarad.
  final TodoItem? existing;
  const ConfirmScreen({super.key, required this.parsed, this.existing, this.audioPath});

  factory ConfirmScreen.edit(TodoItem item) => ConfirmScreen(
        existing: item,
        parsed: ParsedTodo(
          title: item.title,
          when: item.when,
          location: item.location,
          dateAssumed: false,
          timeAssumed: false,
          locationUncertain: false,
          originalText: item.originalText,
          recurrence: item.recurrence,
          reminders: item.reminders,
          priority: item.priority,
          tags: item.tags,
          geofence: item.geofence,
        ),
        audioPath: item.audioPath,
      );

  bool get isEdit => existing != null;

  @override
  State<ConfirmScreen> createState() => _ConfirmScreenState();
}

class _ConfirmScreenState extends State<ConfirmScreen> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  final _locationFocus = FocusNode();
  final _placeSearch = PlaceSearchService();
  Timer? _debounce;
  List<PlaceSuggestion> _suggestions = const [];
  int _searchSeq = 0;
  late DateTime _when;
  RecurrenceRule? _recurrence;
  late Set<int> _reminders;
  late bool _highPriority;
  late final TextEditingController _tags;
  late bool _geofence;
  double? _geofenceLat;
  double? _geofenceLng;
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.parsed.title);
    _location = TextEditingController(text: widget.parsed.location ?? '');
    _when = widget.parsed.when;
    _recurrence = widget.parsed.recurrence;
    _reminders = {...widget.parsed.reminders};
    _highPriority = widget.parsed.priority == TodoPriority.high;
    _tags = TextEditingController(text: widget.parsed.tags.join(', '));
    _geofence = widget.parsed.geofence;
    _geofenceLat = widget.existing?.geofenceLat;
    _geofenceLng = widget.existing?.geofenceLng;
  }

  @override
  void dispose() {
    _title.dispose();
    _debounce?.cancel();
    _location.dispose();
    _locationFocus.dispose();
    _tags.dispose();
    super.dispose();
  }


  void _onLocationChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final seq = ++_searchSeq;
      final results = await _placeSearch.search(value);
      if (!mounted || seq != _searchSeq) return;
      setState(() => _suggestions = results);
    });
  }

  void _pickSuggestion(PlaceSuggestion s) {
    _debounce?.cancel();
    _searchSeq++;
    setState(() {
      _geofenceLat = s.lat;
      _geofenceLng = s.lng;
      _location.text = s.label;
      _location.selection =
          TextSelection.collapsed(offset: s.label.length);
      _suggestions = const [];
    });
  }

  /// Nagyobb, kényelmesebb választó: felnagyított szöveg a dialógusban.
  Widget _bigPicker(BuildContext context, Widget? child) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        textScaler: mq.textScaler.clamp(minScaleFactor: 1.25),
      ),
      child: child!,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _when.isBefore(now.subtract(const Duration(days: 1)))
          ? now
          : _when,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      locale: const Locale('hu'),
      builder: _bigPicker,
    );
    if (d != null) {
      setState(() => _when =
          DateTime(d.year, d.month, d.day, _when.hour, _when.minute));
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
      builder: _bigPicker,
    );
    if (t != null) {
      setState(() => _when =
          DateTime(_when.year, _when.month, _when.day, t.hour, t.minute));
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final existing = widget.existing;
    final item = TodoItem(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      when: _when,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      done: existing?.done ?? false,
      syncState: existing?.syncState ?? SyncState.localOnly,
      calendarEventId: existing?.calendarEventId,
      originalText: widget.parsed.originalText,
      recurrence: _recurrence,
      reminders: _reminders.toList()..sort(),
      priority: _highPriority ? TodoPriority.high : TodoPriority.normal,
      tags: _tags.text
          .split(',')
          .map((t) => t.trim().toLowerCase())
          .where((t) => t.isNotEmpty)
          .toList(),
      audioPath: widget.audioPath,
      geofence: _geofence,
      geofenceLat: _geofenceLat,
      geofenceLng: _geofenceLng,
    );
    // Morfolás: gomb → pipa, kész 300 ms alatt.
    setState(() {
      _saving = false;
      _saved = true;
    });
    await Future.delayed(Motion.dur(context, Motion.done));
    if (mounted) Navigator.of(context).pop(item);
  }

  Widget _uncertainNote(String text) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Icon(Icons.info_outline, size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: Theme.of(context).textTheme.bodyMedium),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.parsed;
    final df = DateFormat('yyyy. MMMM d. (EEEE)', 'hu_HU');
    final tf = DateFormat('HH:mm', 'hu_HU');
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEdit ? 'Teendő módosítása' : 'Teendő ellenőrzése'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            if (!widget.isEdit && p.originalText.isNotEmpty) ...[
              Text('Ezt értettem', style: theme.textTheme.labelSmall),
              const SizedBox(height: 8),
              Text('„${p.originalText}”', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 24),
            ],
            Text('Teendő', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _title,
              style: const TextStyle(fontSize: 16),
              textAlignVertical: TextAlignVertical.center,
              decoration: const InputDecoration(
                hintText: 'Pl. Fogorvos',
                constraints: BoxConstraints(minHeight: 56),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
            const SizedBox(height: 24),
            Text('Mikor', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            // Teljes dátum, nagy érintőfelület, tördelődő felirat:
            // nem vágódik „2026.…”-ra nagy betűnél sem.
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.calendar_today_outlined, size: 24),
                label: Text(
                  df.format(_when),
                  style: const TextStyle(fontSize: 18),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _pickTime,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(64),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.schedule_outlined, size: 24),
                label: Text(
                  tf.format(_when),
                  style: const TextStyle(
                    fontSize: 20,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            if (p.dateAssumed)
              _uncertainNote(
                  'A dátumot nem mondtad ki, ezért ezt feltételeztem. Javítsd, ha nem jó.'),
            if (p.timeAssumed)
              _uncertainNote(
                  'Az időpontot nem mondtad ki, ezért 9:00-t feltételeztem.'),
            const SizedBox(height: 24),
            Text('Hol', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            // A segítő szöveg a mezőn kívül van: a fix 56px-es dobozban
            // a helperText összeszorította a mezőt, a hint kilógott felül.
            TextField(
              controller: _location,
              focusNode: _locationFocus,
              onChanged: _onLocationChanged,
              style: const TextStyle(fontSize: 16),
              textAlignVertical: TextAlignVertical.center,
              decoration: InputDecoration(
                hintText: p.location == null
                    ? 'Hol lesz? Kezdj el gépelni…'
                    : 'Pl. Dunakeszi',
                prefixIcon: const Icon(Icons.place_outlined, size: 20),
                constraints: const BoxConstraints(minHeight: 56),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                enabledBorder: p.location == null && !widget.isEdit
                    ? OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                            color: theme.colorScheme.primary, width: 1.5),
                      )
                    : null,
              ),
            ),
            if (p.location == null && !widget.isEdit)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'A helyszínt nem hallottam ki, add meg itt.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final s in _suggestions)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined, size: 20),
                        title: Text(s.label),
                        subtitle: Text(s.detail,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => _pickSuggestion(s),
                      ),
                  ],
                ),
              ),
            ],
            if (p.locationUncertain)
              _uncertainNote(
                  'A helyszínt csak következtettem, ellenőrizd mentés előtt.'),
            const SizedBox(height: 24),
            Text('Ismétlődés', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            DropdownButtonFormField<RecurrenceRule?>(
              initialValue: _recurrence,
              decoration: const InputDecoration(
                constraints: BoxConstraints(minHeight: 56),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              items: [
                const DropdownMenuItem<RecurrenceRule?>(
                    value: null, child: Text('Nem ismétlődik')),
                DropdownMenuItem(
                  value: const RecurrenceRule(freq: 'daily'),
                  child: const Text('Naponta'),
                ),
                DropdownMenuItem(
                  value: RecurrenceRule(freq: 'weekly', weekday: _when.weekday),
                  child: Text(
                      'Minden héten (${DateFormat('EEEE', 'hu_HU').format(_when)})'),
                ),
                DropdownMenuItem(
                  value: RecurrenceRule(
                      freq: 'weekly', interval: 2, weekday: _when.weekday),
                  child: const Text('Kéthetente'),
                ),
                DropdownMenuItem(
                  value: RecurrenceRule(freq: 'monthly', monthDay: _when.day),
                  child: Text('Havonta ${_when.day}-jén'),
                ),
                if (_recurrence != null &&
                    _recurrence!.freq == 'weekly' &&
                    _recurrence!.weekday != _when.weekday)
                  DropdownMenuItem(
                    value: _recurrence,
                    child: Text(_recurrence!.label),
                  ),
              ],
              onChanged: (v) => setState(() => _recurrence = v),
            ),
            const SizedBox(height: 24),
            Text('Emlékeztetők', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in ReminderOptions.choices)
                  FilterChip(
                    label: Text(ReminderOptions.label(minutes)),
                    selected: _reminders.contains(minutes),
                    onSelected: (sel) => setState(() {
                      if (sel) {
                        _reminders.add(minutes);
                      } else {
                        _reminders.remove(minutes);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: Text('Fontos teendő',
                    style: theme.textTheme.bodyLarge),
              ),
              Switch(
                value: _highPriority,
                onChanged: (v) => setState(() => _highPriority = v),
              ),
            ]),
            Row(children: [
              Expanded(
                child: Text('Szólj, amikor odaérek (helyszín-alapú)',
                    style: theme.textTheme.bodyLarge),
              ),
              Switch(
                value: _geofence,
                onChanged: (v) => setState(() => _geofence = v),
              ),
            ]),
            const SizedBox(height: 16),
            Text('Címkék', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            TextField(
              controller: _tags,
              style: const TextStyle(fontSize: 16),
              decoration: const InputDecoration(
                hintText: 'Pl. munka, otthon',
                constraints: BoxConstraints(minHeight: 56),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
            if (widget.audioPath != null) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => AudioNotePlayer.play(widget.audioPath!),
                icon: const Icon(Icons.play_arrow_outlined, size: 20),
                label: const Text('Hangjegyzet lejátszása'),
              ),
            ],
            const SizedBox(height: 32),
            PressScale(
              onTap: _saving || _saved ? null : _save,
              child: FilledButton(
                onPressed: _saving || _saved ? null : _save,
                child: AnimatedSwitcher(
                  duration: Motion.dur(context, Motion.standard),
                  child: _saved
                      ? const Icon(Icons.check, key: ValueKey('check'))
                      : Text(
                          widget.isEdit
                              ? 'Módosítás mentése'
                              : 'Teendő mentése',
                          key: const ValueKey('label')),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Mégsem'),
            ),
          ],
        ),
      ),
    );
  }
}
