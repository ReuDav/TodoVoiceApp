import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';
import '../parser/hu_parser.dart';
import '../services/place_search.dart';
import '../widgets/motion.dart';

/// Megerősítő képernyő: a felismert mezők szerkeszthetők mentés előtt.
/// A bizonytalan mezőket jelöljük, nem rejtjük el.
class ConfirmScreen extends StatefulWidget {
  final ParsedTodo parsed;
  const ConfirmScreen({super.key, required this.parsed});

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
  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.parsed.title);
    _location = TextEditingController(text: widget.parsed.location ?? '');
    _when = widget.parsed.when;
  }

  @override
  void dispose() {
    _title.dispose();
    _debounce?.cancel();
    _location.dispose();
    _locationFocus.dispose();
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
      _location.text = s.label;
      _location.selection =
          TextSelection.collapsed(offset: s.label.length);
      _suggestions = const [];
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
      locale: const Locale('hu'),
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
    );
    if (t != null) {
      setState(() => _when =
          DateTime(_when.year, _when.month, _when.day, t.hour, t.minute));
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final item = TodoItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: _title.text.trim(),
      when: _when,
      location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      originalText: widget.parsed.originalText,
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
        title: const Text('Teendő ellenőrzése'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text('Ezt értettem', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            Text('„${p.originalText}”', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 24),
            Text('Teendő', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              child: TextField(
                controller: _title,
                style: const TextStyle(fontSize: 16),
                decoration: const InputDecoration(
                  hintText: 'Pl. Fogorvos',
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('Mikor', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 20),
                  label: Text(df.format(_when), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: 16),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule_outlined, size: 20),
                label: Text(tf.format(_when),
                    style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()])),
              ),
            ]),
            if (p.dateAssumed)
              _uncertainNote(
                  'A dátumot nem mondtad ki, ezért ezt feltételeztem. Javítsd, ha nem jó.'),
            if (p.timeAssumed)
              _uncertainNote(
                  'Az időpontot nem mondtad ki, ezért 9:00-t feltételeztem.'),
            const SizedBox(height: 24),
            Text('Hol', style: theme.textTheme.labelSmall),
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              child: TextField(
                controller: _location,
                focusNode: _locationFocus,
                onChanged: _onLocationChanged,
                style: const TextStyle(fontSize: 16),
                decoration: InputDecoration(
                  hintText: p.location == null
                      ? 'Hol lesz? Kezdj el gépelni…'
                      : 'Pl. Dunakeszi',
                  prefixIcon: const Icon(Icons.place_outlined, size: 20),
                  helperText: p.location == null
                      ? 'A helyszínt nem hallottam ki, add meg itt.'
                      : null,
                  enabledBorder: p.location == null
                      ? OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                              color: theme.colorScheme.primary, width: 1.5),
                        )
                      : null,
                ),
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
            Text(
              'Emlékeztető: előző nap 20:00-kor és 2 órával előtte szólok.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 32),
            PressScale(
              onTap: _saving || _saved ? null : _save,
              child: FilledButton(
                onPressed: _saving || _saved ? null : _save,
                child: AnimatedSwitcher(
                  duration: Motion.dur(context, Motion.standard),
                  child: _saved
                      ? const Icon(Icons.check, key: ValueKey('check'))
                      : const Text('Teendő mentése',
                          key: ValueKey('label')),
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
