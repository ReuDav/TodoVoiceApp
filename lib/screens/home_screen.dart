import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/todo_item.dart';
import '../parser/hu_parser.dart';
import 'dart:async';

import 'package:home_widget/home_widget.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/audio_note.dart';
import '../services/calendar.dart';
import '../services/geofence.dart';
import '../services/notifications.dart';
import '../services/share.dart';
import '../services/speech.dart';
import '../services/storage.dart';
import '../services/whisper_speech.dart';
import '../services/widget_sync.dart';
import 'calendar_screen.dart';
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
  final _whisper = WhisperSpeechService();
  late final _geofence = GeofenceService(_notifications);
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
  SpeechEngine _engine = SpeechEngine.whisper;
  bool _transcribing = false;
  int _transcribePercent = 0;
  StreamSubscription<List<SharedMediaFile>>? _shareSub;
  StreamSubscription<Uri?>? _widgetSub;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _textController.dispose();
    _shareSub?.cancel();
    _widgetSub?.cancel();
    _whisper.dispose();
    _geofence.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Hangfelismerő előinicializálása (engedéllyel), hogy az első
    // gombnyomásra már induljon a felvétel.
    _speech.init();
    _engine = await SpeechEngineSettings.load();
    await _notifications.init();
    _initShareIntent();
    _initWidgetLink();
    final items = await _storage.load();
    final connected = await _calendar.signInSilently();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
      _calendarConnected = connected;
    });
    await WidgetSync.update(_items);
    await _geofence.watch(_items);
    await _maybeShowWhatsNew();
  }

  static const appVersion = '1.1.0';

  Future<void> _maybeShowWhatsNew() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString('whats_new_seen') == appVersion || !mounted) return;
    await prefs.setString('whats_new_seen', appVersion);
    if (mounted) await _whatsNewDialog();
  }

  Future<void> _whatsNewDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Újdonságok — HangTeendő $appVersion'),
        content: const SingleChildScrollView(
          child: Text(
            '• Új lila logó: hangsávokból pipa\n'
            '• Whisper beszédfelismerés eszközön (magyar+angol) — '
            'első mikrofonnyomásra tölti le a modellt\n'
            '• Ismétlődő teendők („minden hétfőn…”)\n'
            '• Widgetek kicsi/közepes/nagy — a „Widget” gombbal '
            'vagy Niagara: óra hosszan nyomva → Add custom widget\n'
            '• Naptár-nézet, prioritás és címkék\n'
            '• Emlékeztetők: 1 nappal előtte, előző este, 2 óra, '
            '1 óra, 30/10 perc, időpontban\n'
            '• Megosztás fogadása más appból (Megosztás → HangTeendőbe)\n'
            '• Helyszínjavaslat kiválasztásakor helyalapú '
            'emlékeztető koordinátákkal\n'
            '• Hangjegyzet visszajátszása a kártyán (Whisper módban)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Rendben'),
          ),
        ],
      ),
    );
  }

  Future<void> _pinWidget() async {
    try {
      await HomeWidget.requestPinWidget(
        qualifiedAndroidName:
            'hu.david.hangteendo.HangTeendoWidgetMedium',
      );
      _toast('Ha nem jelent meg választó: Niagara → óra hosszan '
          'nyomva → Add custom widget → HangTeendő. '
          'Ingyenes Niagarában 1 widget fér ki.');
    } catch (_) {
      _toast('Niagara: nyomd hosszan az órát → Add custom widget → '
          'HangTeendő.');
    }
  }

  Future<void> _persist() async {
    await _storage.save(_items);
    await WidgetSync.update(_items);
    await _geofence.watch(_items);
  }

  /// Megosztott szöveg fogadása más appból → elemzés → megerősítés.
  void _initShareIntent() {
    void handle(List<SharedMediaFile> files) {
      for (final f in files) {
        final text = f.path.trim();
        if (text.isNotEmpty && (f.type == SharedMediaType.text || f.type == SharedMediaType.url)) {
          _analyze(text);
          break;
        }
      }
      ReceiveSharingIntent.instance.reset();
    }

    _shareSub = ReceiveSharingIntent.instance.getMediaStream().listen(handle);
    ReceiveSharingIntent.instance.getInitialMedia().then(handle);
  }

  /// Widget mikrofon gombja: hangteendo://record deep linkkel indul felvétel.
  void _initWidgetLink() {
    void handle(Uri? uri) {
      if (uri != null && uri.host == 'record' && !_listening) {
        _toggleListening();
      }
    }

    _widgetSub = HomeWidget.widgetClicked.listen(handle);
    HomeWidget.initiallyLaunchedFromHomeWidget().then(handle);
  }

  List<TodoItem> get _upcoming =>
      _items.where((i) => !i.done && i.when.isAfter(DateTime.now())).toList()
        ..sort(TodoItem.compareForList);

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
    if (_speechBusy || _transcribing) return;
    if (_engine == SpeechEngine.whisper) {
      await _toggleWhisper();
      return;
    }
    await _toggleSystemSpeech();
  }

  Future<void> _toggleWhisper() async {
    if (_listening) {
      setState(() => _listening = false);
      await _finishWhisper();
      return;
    }
    if (!await _whisper.isModelDownloaded()) {
      final ok = await _downloadModelDialog();
      if (!ok) return;
    }
    setState(() {
      _error = null;
      _heard = '';
      _listening = true;
    });
    try {
      await _whisper.startRecording(onSilenceStop: () {
        if (_listening) _toggleWhisper();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _error = e is StateError ? e.message : 'A felvétel nem indult el.';
      });
    }
  }

  Future<void> _finishWhisper() async {
    setState(() {
      _transcribing = true;
      _transcribePercent = 0;
    });
    try {
      final (text, audioPath) = await _whisper.stopAndTranscribe(
        onProgress: (percent) {
          if (mounted) setState(() => _transcribePercent = percent);
        },
      );
      if (!mounted) return;
      setState(() {
        _transcribing = false;
        _heard = text;
      });
      await _analyze(text, audioPath: audioPath);
    } catch (e) {
      if (!mounted) return;
      setState(() => _transcribing = false);
      _toast(
        '${e is StateError ? e.message : 'Whisper hiba.'} '
        'Átváltok a rendszer-felismerőre.',
        seconds: 6,
      );
      await _toggleSystemSpeech();
    }
  }

  /// Modell-letöltés első használatkor, folyamatjelzővel.
  Future<bool> _downloadModelDialog() async {
    var progress = 0.0;
    String? error;
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Whisper modell letöltése'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(
              'A magyar+angol beszédfelismerés eszközön fut. '
              'Egyszeri letöltés: kb. ${WhisperSpeechService.modelSizeMb} MB '
              '(small modell), utána offline működik.',
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(value: progress == 0 ? null : progress),
            const SizedBox(height: 8),
            Text(error ?? '${(progress * 100).round()}%'),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Mégse'),
            ),
            TextButton(
              onPressed: () async {
                setLocal(() => error = null);
                try {
                  await _whisper.downloadModel((p) {
                    if (ctx.mounted) setLocal(() => progress = p);
                  });
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  if (ctx.mounted) {
                    setLocal(() => error =
                        'Letöltési hiba. Ellenőrizd az internetet, vagy '
                        'válts rendszer-felismerőre a beállításokban.');
                  }
                }
              },
              child: const Text('Letöltés'),
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  Future<void> _toggleSystemSpeech() async {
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

  Future<void> _analyze(String text, {String? audioPath}) async {
    if (_analyzing) return;
    _analyzing = true;
    try {
      await _analyzeInner(text, audioPath: audioPath);
    } finally {
      _analyzing = false;
    }
  }

  Future<void> _analyzeInner(String text, {String? audioPath}) async {
    final parsed = _parser.parse(text);
    final item = await Navigator.of(context).push<TodoItem>(
      MaterialPageRoute(
          builder: (_) => ConfirmScreen(parsed: parsed, audioPath: audioPath)),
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
      // Ismétlődő teendő: következő alkalom létrehozása.
      if (item.recurrence != null) {
        final next = TodoItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: item.title,
          when: item.recurrence!.nextAfter(item.when),
          location: item.location,
          originalText: item.originalText,
          recurrence: item.recurrence,
          reminders: item.reminders,
          priority: item.priority,
          tags: item.tags,
          geofence: item.geofence,
          geofenceLat: item.geofenceLat,
          geofenceLng: item.geofenceLng,
        );
        setState(() => _items = [..._items, next]);
        await _persist();
        await _notifications.scheduleFor(next);
        _toast('Következő alkalom: '
            '${DateFormat('MMMM d. HH:mm', 'hu_HU').format(next.when)}');
        // A naptárban az RRULE már tartalmazza a következő alkalmat is.
      }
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
                ? i.copyWith(
                    syncState: eventId != null
                        ? SyncState.synced
                        : SyncState.syncFailed,
                    calendarEventId: eventId ?? i.calendarEventId,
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

  Future<void> _settingsDialog() async {
    final downloaded = await _whisper.isModelDownloaded();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Beállítások'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: Text('Beszédfelismerő motor'),
            ),
            RadioListTile<SpeechEngine>(
              value: SpeechEngine.whisper,
              groupValue: _engine,
              title: const Text('Whisper (eszközön)'),
              subtitle: Text(downloaded
                  ? 'Small modell letöltve, magyar+angol, offline'
                  : 'Small modell: kb. ${WhisperSpeechService.modelSizeMb} MB letöltés'),
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _engine = v);
                setLocal(() {});
                await SpeechEngineSettings.save(v);
              },
            ),
            RadioListTile<SpeechEngine>(
              value: SpeechEngine.system,
              groupValue: _engine,
              title: const Text('Rendszer (Google)'),
              subtitle: const Text('Magyar felismerés, internet kellhet'),
              onChanged: (v) async {
                if (v == null) return;
                setState(() => _engine = v);
                setLocal(() {});
                await SpeechEngineSettings.save(v);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('Otthon helyének mentése'),
              subtitle: const Text(
                  'A „amikor hazaérek” teendőkhöz az aktuális helyed'),
              onTap: () async {
                final ok = await _geofence.saveCurrentAsHome();
                if (ctx.mounted) {
                  _toast(ok
                      ? 'Otthon helye elmentve.'
                      : 'Nem sikerült: ellenőrizd a helymeghatározást és az engedélyt.');
                }
              },
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kész'),
            ),
          ],
        ),
      ),
    );
  }

  /// Prioritás/címke/ismétlődés jelölések egy sorban.
  Widget _badges(ThemeData theme, TodoItem item) {
    final chips = <Widget>[
      if (item.priority == TodoPriority.high)
        const Chip(
          avatar: Icon(Icons.star, size: 16),
          label: Text('Fontos'),
          visualDensity: VisualDensity.compact,
        ),
      if (item.recurrence != null)
        Chip(
          avatar: const Icon(Icons.repeat, size: 16),
          label: Text(item.recurrence!.label),
          visualDensity: VisualDensity.compact,
        ),
      if (item.geofence)
        const Chip(
          avatar: Icon(Icons.place_outlined, size: 16),
          label: Text('Odaérkezéskor'),
          visualDensity: VisualDensity.compact,
        ),
      for (final tag in item.tags)
        Chip(label: Text('#$tag'), visualDensity: VisualDensity.compact),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(spacing: 8, runSpacing: 4, children: chips),
    );
  }

  Widget? _audioButton(TodoItem item) {
    if (item.audioPath == null) return null;
    return Tooltip(
      message: 'Hangjegyzet lejátszása',
      child: IconButton(
        onPressed: () => AudioNotePlayer.play(item.audioPath!),
        icon: const Icon(Icons.play_circle_outline, size: 20),
      ),
    );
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
                              'Mondd be a teendőt, beteszem időbe és térbe. '
                              'v$appVersion',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: 'Naptár-nézet',
                        child: IconButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CalendarScreen(
                                items: _items,
                                onTapItem: (item) {
                                  Navigator.of(context).pop();
                                  _editItem(item);
                                },
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.calendar_month_outlined),
                          iconSize: 24,
                        ),
                      ),
                      Tooltip(
                        message: 'Beállítások',
                        child: IconButton(
                          onPressed: _settingsDialog,
                          icon: const Icon(Icons.settings_outlined),
                          iconSize: 24,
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
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ActionChip(
                      avatar: const Icon(Icons.calendar_month_outlined,
                          size: 18),
                      label: const Text('Naptár'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CalendarScreen(
                            items: _items,
                            onTapItem: (item) {
                              Navigator.of(context).pop();
                              _editItem(item);
                            },
                          ),
                        ),
                      ),
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.widgets_outlined, size: 18),
                      label: const Text('Widget hozzáadása'),
                      onPressed: _pinWidget,
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.new_releases_outlined,
                          size: 18),
                      label: const Text('Újdonságok'),
                      onPressed: _whatsNewDialog,
                    ),
                    ActionChip(
                      avatar:
                          const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('Beállítások'),
                      onPressed: _settingsDialog,
                    ),
                  ]),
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
            if (_transcribing)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(children: [
                  LinearProgressIndicator(
                      value: _transcribePercent == 0
                          ? null
                          : _transcribePercent / 100),
                  const SizedBox(height: 8),
                  Text('Átírás Whisperrel… $_transcribePercent%',
                      style: theme.textTheme.bodyMedium),
                ]),
              )
            else if (_listening || _heard.isNotEmpty)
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
          _badges(theme, item),
          const SizedBox(height: 16),
          Row(children: [
            Flexible(child: _syncBadge(theme, item)),
            ?_audioButton(item),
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
                          _badges(theme, item),
                          const SizedBox(height: 4),
                          _syncBadge(theme, item),
                        ],
                      ),
                    ),
                    ?_audioButton(item),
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
