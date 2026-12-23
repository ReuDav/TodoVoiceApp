import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';
import '../parser/hu_parser.dart';
import '../services/calendar.dart';
import '../services/notifications.dart';
import '../services/share.dart';
import '../services/speech.dart';
import '../services/storage.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import 'confirm_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = TodoStorage();
  final _speech = SpeechService();
  final _calendar = CalendarService();
  final _notifications = NotificationService();
  final _share = ShareService();
  final _parser = HuTodoParser();
  final _textController = TextEditingController();

  List<TodoItem> _items = [];
  bool _loading = true;
  bool _listening = false;
  String _heard = '';
  String? _error;
  bool _calendarConnected = false;
  bool _analyzing = false;
  bool _speechBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Hangfelismerő előinicializálása (engedéllyel), hogy az első
    // gombnyomásra már induljon a felvétel.
    _speech.init();
    await _notifications.init();
    final items = await _storage.load();
    final connected = await _calendar.signInSilently();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
      _calendarConnected = connected;
    });
  }

  Future<void> _persist() => _storage.save(_items);

  List<TodoItem> get _upcoming =>
      _items.where((i) => !i.done && i.when.isAfter(DateTime.now())).toList()
        ..sort((a, b) => a.when.compareTo(b.when));

  void _toast(String message, {int seconds = 4}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: Duration(seconds: seconds),
      ),
    );
  }

  // ---- Bevitel ---------------------------------------------------------
  Future<void> _toggleListening() async {
    if (_speechBusy) return; // dupla koppintás ne indítson/leállítson
    if (_listening) {
      // Manuális leállítás: a szolgáltatás final eredményként kézbesíti
      // a felismert szöveget, azt elemezzük (nem itt, különben dupla).
      setState(() => _listening = false);
      await _speech.stop();
      return;
    }
    _speechBusy = true;
    // Azonnal hallgató állapot, még az indítás előtt: a köztes
    // státuszok (offline hiba → online fallback) nem állítják le.
    setState(() {
      _error = null;
      _heard = '';
      _listening = true;
    });
    try {
      await _speech.listen(
        onResult: (text, isFinal) {
          if (!mounted) return;
          setState(() => _heard = text);
          if (isFinal) {
            setState(() => _listening = false);
            if (text.trim().isNotEmpty) _analyze(text);
          }
        },
        onError: (message) {
          if (!mounted) return;
          setState(() {
            _listening = false;
            _error = message;
          });
          _toast(message, seconds: 6);
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _error = e is StateError
            ? e.message
            : 'A hangfelismerés nem indult el. Ellenőrizd a '
                'mikrofonengedélyt, vagy írd be a teendőt.';
      });
    } finally {
      _speechBusy = false;
    }
  }

  Future<void> _analyze(String text) async {
    if (_analyzing) return;
    _analyzing = true;
    try {
      await _analyzeInner(text);
    } finally {
      _analyzing = false;
    }
  }

  Future<void> _analyzeInner(String text) async {
    final parsed = _parser.parse(text);
    final item = await Navigator.of(context).push<TodoItem>(
      MaterialPageRoute(builder: (_) => ConfirmScreen(parsed: parsed)),
    );
    if (item == null || !mounted) return;
    setState(() => _items = [..._items, item]);
    await _persist();
    await _notifications.scheduleFor(item);
    _textController.clear();
    setState(() => _heard = '');
    _toast('Mentve a telefonra: ${item.title}');
    await _syncToCalendar(item);
  }

  Future<bool> _syncToCalendar(TodoItem item, {bool notify = true}) async {
    if (!_calendarConnected) {
      if (notify) {
        _toast(
          'Naptárba nem került be: nincs csatlakoztatva a Google Naptár. '
          'A teendő a telefonon mentve van.',
          seconds: 6,
        );
      }
      return false;
    }
    final eventId = await _calendar.insertEvent(item);
    if (!mounted) return eventId != null;
    setState(() {
      _items = _items
          .map((i) => i.id == item.id
              ? i.copyWith(
                  syncState:
                      eventId != null ? SyncState.synced : SyncState.syncFailed,
                  calendarEventId: eventId,
                )
              : i)
          .toList();
    });
    await _persist();
    if (notify) {
      final df = DateFormat('MMMM d. HH:mm', 'hu_HU');
      _toast(
        eventId != null
            ? 'Bekerült a Google Naptárba: ${item.title}, '
                '${df.format(item.when)}'
            : 'Naptárba nem került be: '
                '${_calendar.lastError ?? 'ismeretlen hiba'}',
        seconds: 6,
      );
    }
    return eventId != null;
  }

  Future<void> _connectCalendar() async {
    final ok = await _calendar.signIn();
    if (!mounted) return;
    setState(() => _calendarConnected = ok);
    _toast(
      ok
          ? 'Google Naptár csatlakoztatva: ${_calendar.accountEmail}'
          : 'A Google-bejelentkezés nem sikerült: '
              '${_calendar.lastError ?? 'ismeretlen hiba'}',
      seconds: 6,
    );
    if (ok) {
      final pending = _items
          .where((i) => !i.done && i.syncState != SyncState.synced)
          .toList();
      var synced = 0;
      for (final item in pending) {
        if (await _syncToCalendar(item, notify: false)) synced++;
      }
      if (pending.isNotEmpty) {
        _toast(
          synced == pending.length
              ? 'Szinkron kész: $synced teendő bekerült a Google Naptárba.'
              : 'Szinkron: $synced/${pending.length} teendő került be a '
                  'Google Naptárba. Hiba: '
                  '${_calendar.lastError ?? 'ismeretlen'}',
          seconds: 6,
        );
      }
    }
  }

  // ---- Műveletek -------------------------------------------------------
  Future<void> _toggleDone(TodoItem item) async {
    final updated = item.copyWith(done: !item.done);
    setState(() =>
        _items = _items.map((i) => i.id == item.id ? updated : i).toList());
    await _persist();
    if (updated.done) {
      await _notifications.cancelFor(updated);
    } else {
      await _notifications.scheduleFor(updated);
    }
  }

  Future<void> _deleteWithUndo(TodoItem item) async {
    final index = _items.indexWhere((i) => i.id == item.id);
    setState(() => _items = _items.where((i) => i.id != item.id).toList());
    await _persist();
    await _notifications.cancelFor(item);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text('Törölve: ${item.title}'),
        duration: const Duration(seconds: 5), // 5 másodperces visszavonás
        action: SnackBarAction(
          label: 'Visszavonás',
          onPressed: () async {
            setState(() {
              final list = [..._items];
              list.insert(index.clamp(0, list.length), item);
              _items = list;
            });
            await _persist();
            await _notifications.scheduleFor(item);
          },
        ),
      ),
    );
    final reason = await controller.closed;
    if (reason != SnackBarClosedReason.action && item.calendarEventId != null) {
      await _calendar.deleteEvent(item.calendarEventId!);
    }
  }

  Future<void> _editItem(TodoItem item) async {
    final edited = await Navigator.of(context).push<TodoItem>(
      MaterialPageRoute(builder: (_) => ConfirmScreen.edit(item)),
    );
    if (edited == null || !mounted) return;
    setState(() =>
        _items = _items.map((i) => i.id == edited.id ? edited : i).toList());
    await _persist();
    // Emlékeztetők újraütemezése az új időpontra/helyszínre.
    await _notifications.scheduleFor(edited);
    _toast('Módosítva: ${edited.title}');
    if (_calendarConnected) {
      final eventId = edited.calendarEventId != null
          ? await _calendar.updateEvent(edited)
          : await _calendar.insertEvent(edited);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map((i) => i.id == edited.id
                ? TodoItem(
                    id: i.id,
                    title: i.title,
                    when: i.when,
                    location: i.location,
                    done: i.done,
                    syncState: eventId != null
                        ? SyncState.synced
                        : SyncState.syncFailed,
                    calendarEventId: eventId ?? i.calendarEventId,
                    originalText: i.originalText,
                  )
                : i)
            .toList();
      });
      await _persist();
      _toast(
        eventId != null
            ? 'A Google Naptár esemény is frissült.'
            : 'A naptár frissítése nem sikerült: '
                '${_calendar.lastError ?? 'ismeretlen hiba'}',
        seconds: 6,
      );
    }
  }

  /// Kártya menü: módosítás és törlés minden teendő-kártyán.
  Widget _itemMenu(TodoItem item) {
    return PopupMenuButton<String>(
      tooltip: 'Teendő műveletei',
      icon: const Icon(Icons.more_vert, size: 20),
      onSelected: (value) {
        if (value == 'edit') _editItem(item);
        if (value == 'delete') _confirmDelete(item);
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'edit',
          child: Row(children: [
            Icon(Icons.edit_outlined, size: 20),
            SizedBox(width: 12),
            Text('Módosítás'),
          ]),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(children: [
            Icon(Icons.delete_outline, size: 20, color: AppTokens.danger),
            SizedBox(width: 12),
            Text('Törlés', style: TextStyle(color: AppTokens.danger)),
          ]),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(TodoItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Teendő törlése'),
        content: Text(
          'Törlöd ezt a teendőt: „${item.title}”?\n'
          'Az emlékeztetők'
          '${item.calendarEventId != null ? ' és a Google Naptár esemény' : ''}'
          ' is törlődnek. 5 másodpercig visszavonható.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Megtartás'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTokens.danger),
            child: const Text('Teendő törlése'),
          ),
        ],
      ),
    );
    if (ok == true) _deleteWithUndo(item);
  }

  // ---- Felület ---------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final upcoming = _upcoming;
    final next = upcoming.isEmpty ? null : upcoming.first;
    final rest = upcoming.length > 1 ? upcoming.sublist(1) : <TodoItem>[];
    final done = _items.where((i) => i.done).toList();

    return Scaffold(
      body: SafeArea(
        child: _loading
            ? const TodoSkeleton()
            : ListView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('HangTeendő',
                                style: theme.textTheme.titleLarge),
                            const SizedBox(height: 4),
                            Text(
                              'Mondd be a teendőt, beteszem időbe és térbe.',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: _calendarConnected
                            ? 'Google Naptár csatlakoztatva'
                            : 'Google Naptár csatlakoztatása',
                        child: IconButton(
                          onPressed:
                              _calendarConnected ? null : _connectCalendar,
                          icon: Icon(
                            _calendarConnected
                                ? Icons.event_available_outlined
                                : Icons.event_outlined,
                          ),
                          iconSize: 24,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _calendarStatusCard(theme),
                  const SizedBox(height: 24),
                  if (_error != null) ...[
                    AppCard(
                      child: Row(children: [
                        const Icon(Icons.mic_off_outlined, size: 20),
                        const SizedBox(width: 16),
                        Expanded(
                            child: Text(_error!,
                                style: theme.textTheme.bodyMedium)),
                      ]),
                    ),
                    const SizedBox(height: 24),
                  ],
                  if (next == null && done.isEmpty)
                    _emptyState(theme)
                  else ...[
                    if (next != null) _nextCard(theme, next),
                    if (rest.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('További teendők',
                          style: theme.textTheme.labelSmall),
                      const SizedBox(height: 8),
                      for (var i = 0; i < rest.length; i++)
                        StaggerIn(
                          index: i,
                          child: _todoRow(theme, rest[i]),
                        ),
                    ],
                    if (done.isNotEmpty) ...[
                      const SizedBox(height: 24),
                      Text('Kész', style: theme.textTheme.labelSmall),
                      const SizedBox(height: 8),
                      for (final item in done) _todoRow(theme, item),
                    ],
                  ],
                ],
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (_listening || _heard.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  _heard.isEmpty ? 'Hallgatlak…' : '„$_heard”',
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              ),
            Row(children: [
              Expanded(
                child: SizedBox(
                  height: 56,
                  child: TextField(
                    controller: _textController,
                    style: const TextStyle(fontSize: 16),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (v) {
                      if (v.trim().isNotEmpty) _analyze(v);
                    },
                    decoration: const InputDecoration(
                      hintText: 'Pl. holnap 15 órakor fogorvos Dunakeszin',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              // Egy primary akció: a mikrofon. Morfolás: mic → stop → pipa.
              Tooltip(
                message:
                    _listening ? 'Felvétel leállítása' : 'Teendő bemondása',
                child: PressScale(
                  onTap: _toggleListening,
                  child: FilledButton(
                    onPressed: _toggleListening,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(56, 56),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      backgroundColor: _listening
                          ? AppTokens.danger
                          : theme.colorScheme.primary,
                    ),
                    child: AnimatedSwitcher(
                      duration: Motion.dur(context, Motion.standard),
                      transitionBuilder: (child, anim) =>
                          ScaleTransition(scale: anim, child: child),
                      child: Icon(
                        _listening ? Icons.stop : Icons.mic_none_outlined,
                        key: ValueKey(_listening),
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _calendarStatusCard(ThemeData theme) {
    final syncedCount =
        _items.where((i) => i.syncState == SyncState.synced).length;
    final tf = DateFormat('HH:mm', 'hu_HU');
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              _calendarConnected
                  ? Icons.event_available_outlined
                  : Icons.event_busy_outlined,
              size: 20,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _calendarConnected
                    ? 'Google Naptár csatlakoztatva: '
                        '${_calendar.accountEmail ?? ''}'
                    : 'Google Naptár nincs csatlakoztatva',
                style: theme.textTheme.bodyLarge,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
          const SizedBox(height: 8),
          Text(
            _calendarConnected
                ? 'Szinkronizált teendők: $syncedCount'
                    '${_calendar.lastSyncAt != null ? ' · Utolsó szinkron: ${tf.format(_calendar.lastSyncAt!)} (${_calendar.lastSyncOk == true ? 'sikeres' : 'sikertelen'})' : ''}'
                : 'A teendők helyben mentve vannak. '
                    'Google Naptárba is kerüljenek?',
            style: theme.textTheme.bodyMedium,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          if (_calendarConnected && _calendar.lastSyncMessage != null) ...[
            const SizedBox(height: 4),
            Text(_calendar.lastSyncMessage!,
                style: theme.textTheme.bodyMedium,
                maxLines: 3,
                overflow: TextOverflow.ellipsis),
          ],
          if (!_calendarConnected) ...[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _connectCalendar,
                child: const Text('Csatlakoztatás'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Még nincs teendőd', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            'Azért üres, mert még nem rögzítettél teendőt. '
            'Mondd be például: „holnap délután 3-kor fogorvos Dunakeszin”.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _toggleListening,
            icon: const Icon(Icons.mic_none_outlined, size: 20),
            label: const Text('Teendő bemondása'),
          ),
        ],
      ),
    );
  }

  /// A következő teendő a hős: az időpont a legnagyobb szám.
  Widget _nextCard(ThemeData theme, TodoItem item) {
    final df = DateFormat('MMMM d. (EEEE)', 'hu_HU');
    final tf = DateFormat('HH:mm', 'hu_HU');
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Következő teendő', style: theme.textTheme.labelSmall),
          const SizedBox(height: 8),
          Text(tf.format(item.when), style: theme.textTheme.headlineLarge),
          const SizedBox(height: 4),
          Text(df.format(item.when), style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Text(item.title,
              style: theme.textTheme.titleLarge,
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
          if (item.location != null) ...[
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.place_outlined,
                  size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(item.location!,
                    style: theme.textTheme.bodyLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Flexible(child: _syncBadge(theme, item)),
            Tooltip(
              message: 'Teendő elküldése üzenetben',
              child: IconButton(
                onPressed: () => _share.shareViaMessenger(item),
                icon: const Icon(Icons.send_outlined, size: 20),
              ),
            ),
            Tooltip(
              message: 'Késznek jelölés',
              child: IconButton(
                onPressed: () => _toggleDone(item),
                icon: const Icon(Icons.check_circle_outline, size: 20),
              ),
            ),
            _itemMenu(item),
          ]),
        ],
      ),
    );
  }

  Widget _syncBadge(ThemeData theme, TodoItem item) {
    final (icon, label) = switch (item.syncState) {
      SyncState.synced => (Icons.event_available_outlined, 'Naptárban'),
      SyncState.syncFailed => (Icons.sync_problem_outlined, 'Szinkronhiba'),
      SyncState.localOnly => (Icons.phone_android_outlined, 'Csak a telefonon'),
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
      const SizedBox(width: 8),
      Flexible(
        child: Text(label,
            style: theme.textTheme.bodyMedium, overflow: TextOverflow.ellipsis),
      ),
    ]);
  }

  /// Teendő-kártya. A kész állapot ugyanaz a kártyaforma, csak
  /// kevésbé kiemelt: halványabb felület, piros áthúzott cím,
  /// smooth (250–300 ms ease-out) átmenettel.
  Widget _todoRow(ThemeData theme, TodoItem item) {
    final df = DateFormat('MMM d. HH:mm', 'hu_HU');
    final scheme = theme.colorScheme;
    final done = item.done;
    final doneRed = theme.brightness == Brightness.dark
        ? const Color(0xFFF87171)
        : AppTokens.danger;
    final muted = scheme.onSurfaceVariant.withValues(alpha: done ? 0.55 : 1.0);
    final duration = Motion.dur(context, Motion.done);
    return Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        ),
        child:
            const Icon(Icons.delete_outline, size: 24, color: AppTokens.danger),
      ),
      onDismissed: (_) => _deleteWithUndo(item),
      child: AnimatedContainer(
        duration: duration,
        curve: Motion.curve,
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: done
              ? scheme.surfaceContainerHighest.withValues(alpha: 0.45)
              : scheme.surface,
          borderRadius: BorderRadius.circular(AppTokens.radiusCard),
          border: Border.all(
            color: scheme.outline.withValues(alpha: done ? 0.5 : 1.0),
            width: 1,
          ),
          boxShadow: done ? const [] : AppTokens.shadowCard,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _editItem(item),
            onLongPress: () => _confirmDelete(item),
            borderRadius: BorderRadius.circular(AppTokens.radiusCard),
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.spaceM),
              child: AnimatedOpacity(
                duration: duration,
                curve: Motion.curve,
                opacity: done ? 0.75 : 1.0,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 76,
                      child: AnimatedDefaultTextStyle(
                        duration: duration,
                        curve: Motion.curve,
                        style: (theme.textTheme.bodyMedium ?? const TextStyle())
                            .copyWith(
                          color: muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        child: Text(df.format(item.when),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedDefaultTextStyle(
                            duration: duration,
                            curve: Motion.curve,
                            style:
                                (theme.textTheme.bodyLarge ?? const TextStyle())
                                    .copyWith(
                              color: done ? doneRed : scheme.onSurface,
                              decoration: done
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationColor: doneRed,
                              decorationThickness: 2,
                            ),
                            child: Text(item.title,
                                maxLines: 3, overflow: TextOverflow.ellipsis),
                          ),
                          if (item.location != null)
                            AnimatedDefaultTextStyle(
                              duration: duration,
                              curve: Motion.curve,
                              style: (theme.textTheme.bodyMedium ??
                                      const TextStyle())
                                  .copyWith(color: muted),
                              child: Text(item.location!,
                                  maxLines: 2, overflow: TextOverflow.ellipsis),
                            ),
                          const SizedBox(height: 4),
                          _syncBadge(theme, item),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'Teendő elküldése üzenetben',
                      child: IconButton(
                        onPressed: () => _share.shareViaMessenger(item),
                        icon: const Icon(Icons.send_outlined, size: 20),
                      ),
                    ),
                    Tooltip(
                      message: done ? 'Visszanyitás' : 'Késznek jelölés',
                      child: IconButton(
                        onPressed: () => _toggleDone(item),
                        icon: AnimatedSwitcher(
                          duration: duration,
                          transitionBuilder: (child, anim) =>
                              ScaleTransition(scale: anim, child: child),
                          child: Icon(
                            done
                                ? Icons.check_circle
                                : Icons.check_circle_outline,
                            key: ValueKey(done),
                            size: 20,
                            color: done ? doneRed : muted,
                          ),
                        ),
                      ),
                    ),
                    _itemMenu(item),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
