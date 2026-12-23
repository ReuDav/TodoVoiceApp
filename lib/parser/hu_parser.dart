/// Magyar nyelvű teendő-elemző.
///
/// Bemenet: szabad szöveg (hangfelismerésből vagy gépelve), pl.
/// „holnap délután 3-kor fogorvos Dunakeszin”.
/// Kimenet: teendő szövege, dátum-idő, helyszín, és bizonytalansági jelzések,
/// hogy a megerősítő képernyő a bizonytalan mezőket kiemelhesse.
import '../models/todo_item.dart';

class ParsedTodo {
  final String title;
  final DateTime when;
  final String? location;

  /// Igaz, ha a dátumot nem mondta ki a felhasználó (alapértelmezés).
  final bool dateAssumed;

  /// Igaz, ha az időpontot nem mondta ki a felhasználó (alap: 9:00).
  final bool timeAssumed;

  /// Igaz, ha a helyszínt csak heurisztika találta (ellenőrizendő).
  final bool locationUncertain;

  final String originalText;
  final RecurrenceRule? recurrence;
  final List<int> reminders;
  final TodoPriority priority;
  final List<String> tags;
  final bool geofence;

  const ParsedTodo({
    required this.title,
    required this.when,
    required this.location,
    required this.dateAssumed,
    required this.timeAssumed,
    required this.locationUncertain,
    required this.originalText,
    this.recurrence,
    this.reminders = ReminderOptions.defaults,
    this.priority = TodoPriority.normal,
    this.tags = const [],
    this.geofence = false,
  });

  bool get hasUncertainty => dateAssumed || timeAssumed || locationUncertain;
}

class HuTodoParser {
  static const _months = {
    'január': 1,
    'február': 2,
    'március': 3,
    'április': 4,
    'május': 5,
    'június': 6,
    'július': 7,
    'augusztus': 8,
    'szeptember': 9,
    'október': 10,
    'november': 11,
    'december': 12,
  };

  static const _weekdays = {
    'hétfő': DateTime.monday,
    'hétfőn': DateTime.monday,
    'kedd': DateTime.tuesday,
    'kedden': DateTime.tuesday,
    'szerda': DateTime.wednesday,
    'szerdán': DateTime.wednesday,
    'csütörtök': DateTime.thursday,
    'csütörtökön': DateTime.thursday,
    'péntek': DateTime.friday,
    'pénteken': DateTime.friday,
    'szombat': DateTime.saturday,
    'szombaton': DateTime.saturday,
    'vasárnap': DateTime.sunday,
  };

  static const _numberWords = {
    'nulla': 0,
    'egy': 1,
    'kettő': 2,
    'két': 2,
    'három': 3,
    'négy': 4,
    'öt': 5,
    'hat': 6,
    'hét': 7,
    'nyolc': 8,
    'kilenc': 9,
    'tíz': 10,
    'tizenegy': 11,
    'tizenkettő': 12,
    'tizenkét': 12,
    'tizenhárom': 13,
    'tizennégy': 14,
    'tizenöt': 15,
    'tizenhat': 16,
    'tizenhét': 17,
    'tizennyolc': 18,
    'tizenkilenc': 19,
    'húsz': 20,
    'huszonegy': 21,
    'huszonkettő': 22,
    'huszonkét': 22,
    'huszonhárom': 23,
    'huszonnégy': 24,
  };

  /// Számjegy vagy számnév (leghosszabb alak elöl, hogy a „tizenkettő”
  /// ne „tíz” + maradékként illeszkedjen).
  static final _numAlt = (_numberWords.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length)))
      .join('|');
  static final _numPattern = '(?:\\d{1,2}|$_numAlt)';

  /// Ismert helykifejezések: kulcs = keresett alak, érték = megjelenítendő.
  static const _knownPlaces = {
    'otthon': 'Otthon',
    'az irodában': 'Iroda',
    'irodában': 'Iroda',
    'irodába': 'Iroda',
    'anyuéknál': 'Anyuéknál',
    'apuéknál': 'Apuéknál',
    'anyunál': 'Anyunál',
    'apunál': 'Apunál',
    'munkahelyen': 'Munkahely',
    'munkahelyre': 'Munkahely',
    'iskolában': 'Iskola',
    'kórházban': 'Kórház',
    'rendelőben': 'Rendelő',
    'rendelőbe': 'Rendelő',
    'boltban': 'Bolt',
    'boltba': 'Bolt',
    'edzőteremben': 'Edzőterem',
    'edzőterembe': 'Edzőterem',
    'repülőtéren': 'Repülőtér',
    'pályaudvaron': 'Pályaudvar',
    'állomáson': 'Állomás',
    'fogorvosnál': 'Fogorvos',
    'fogorvoshoz': 'Fogorvos',
    'orvosnál': 'Orvos',
    'orvoshoz': 'Orvos',
    'háziorvosnál': 'Háziorvos',
    'állatorvosnál': 'Állatorvos',
    'pszichológusnál': 'Pszichológus',
    'fodrásznál': 'Fodrász',
    'autószerelőnél': 'Autószerelő',
    'szerelőnél': 'Szerelő',
    'ügyvédnél': 'Ügyvéd',
    'közjegyzőnél': 'Közjegyző',
    'önkormányzatnál': 'Önkormányzat',
    'iskolába': 'Iskola',
    'óvodában': 'Óvoda',
    'óvodába': 'Óvoda',
    'egyetemen': 'Egyetem',
    'egyetemre': 'Egyetem',
    'templomban': 'Templom',
    'moziban': 'Mozi',
    'színházban': 'Színház',
    'étteremben': 'Étterem',
    'kávézóban': 'Kávézó',
    'gyógyszertárban': 'Gyógyszertár',
    'gyógyszertárba': 'Gyógyszertár',
    'postán': 'Posta',
    'postára': 'Posta',
    'bankban': 'Bank',
    'könyvtárban': 'Könyvtár',
    'uszodában': 'Uszoda',
    'konditeremben': 'Konditerem',
    'parkban': 'Park',
    'piacon': 'Piac',
    'temetőben': 'Temető',
    'rendőrségen': 'Rendőrség',
    'bevásárlóközpontban': 'Bevásárlóközpont',
    'plázában': 'Pláza',
    'plázába': 'Pláza',
  };

  static const _fillers = [
    'emlékeztess',
    'emlékeztessél',
    'tedd be',
    'írd fel',
    'írd be',
    'jegyzeteld fel',
    'kérlek',
    'légy szíves',
    'hogy',
    'arra',
    'azt',
  ];

  ParsedTodo parse(String input, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    var text = input.trim().replaceAll(RegExp(r'\s+'), ' ');
    final original = text;
    // A kivágáshoz kisbetűs másolatot használunk, de a helynév
    // nagybetűs alakját az eredetiből vesszük vissza.
    var work = ' ${text.toLowerCase()} ';

    DateTime? date;
    var dateAssumed = false;
    int? hour;
    int minute = 0;
    var timeAssumed = false;
    String? location;
    var locationUncertain = false;

    Match? m;
    String cut(Match m) {
      final removed = work.substring(m.start, m.end);
      work = work.replaceRange(m.start, m.end, ' ');
      return removed.trim();
    }

    // ---- Prioritás, címke, emlékeztető, ismétlődés, geofence ----------
    // Ezeket az idő-/dátum-elemzés előtt vágjuk ki, hogy pl. a „fél órával
    // előtte” ne időpontként értelmeződjön.
    var priority = TodoPriority.normal;
    final tags = <String>[];
    var reminders = <int>[];
    RecurrenceRule? recurrence;
    var geofence = false;
    DateTime? recurrenceFirstDate;

    // Címke-előtag: „munka: …”, „otthon: …”, „#munka”
    m = RegExp(r'^\s*([\p{L}][\p{L}\-]{1,20})\s*:\s*', unicode: true)
        .firstMatch(work);
    if (m != null && m.group(1) != 'fontos' && m.group(1) != 'sürgős') {
      tags.add(m.group(1)!);
      cut(m);
    }
    for (final hm
        in RegExp(r'#([\p{L}][\p{L}\-]*)', unicode: true).allMatches(work).toList()) {
      tags.add(hm.group(1)!);
    }
    work = work.replaceAll(RegExp(r'#[\p{L}][\p{L}\-]*', unicode: true), ' ');

    m = RegExp(r'(?<![\p{L}\d])(fontos|sürgős|nagyon fontos)(?![\p{L}\d])\s*:?',
            unicode: true)
        .firstMatch(work);
    if (m != null) {
      priority = TodoPriority.high;
      cut(m);
    }

    // Emlékeztető: „szólj fél órával előtte”, „emlékeztess 10 perccel előtte”,
    // „szólj előző este”, „2 órával előtte szólj”
    final reminderPatterns = <(RegExp, int)>[
      (RegExp(r'(?<![\p{L}\d])(?:szólj|emlékeztess(?:él)?|jelezz)?\s*előző\s+(?:este|nap)(?:\s+este)?(?![\p{L}\d])', unicode: true), ReminderOptions.dayBeforeEvening),
      (RegExp(r'(?<![\p{L}\d])(?:szólj|emlékeztess(?:él)?)?\s*fél\s+órával\s+előtte(?![\p{L}\d])', unicode: true), 30),
      (RegExp(r'(?<![\p{L}\d])(?:szólj|emlékeztess(?:él)?)?\s*(\d{1,3})\s*perccel\s+előtte(?![\p{L}\d])', unicode: true), -2),
      (RegExp(r'(?<![\p{L}\d])(?:szólj|emlékeztess(?:él)?)?\s*(\d{1,2}|egy|két|kettő|három)\s*órával\s+előtte(?![\p{L}\d])', unicode: true), -3),
    ];
    for (final (re, code) in reminderPatterns) {
      final rm = re.firstMatch(work);
      if (rm != null) {
        final value = switch (code) {
          -2 => int.parse(rm.group(1)!),
          -3 => _numValue(rm.group(1)!) * 60,
          _ => code,
        };
        if (!reminders.contains(value)) reminders.add(value);
        cut(rm);
      }
    }
    if (reminders.isEmpty) reminders = [...ReminderOptions.defaults];

    // Geofence: „amikor hazaérek”, „odaérve”, „hazaérve szólj”
    m = RegExp(
            r'(?<![\p{L}\d])(?:amikor\s+|ha\s+)?(hazaérek|hazaérve|odaérek|odaérve|megérkezem|megérkezve)(?![\p{L}\d])',
            unicode: true)
        .firstMatch(work);
    if (m != null) {
      geofence = true;
      cut(m);
    }

    // Ismétlődés
    final wdAltAll = _weekdays.keys.join('|');
    // minden második kedden / minden 2. kedden
    m = RegExp(
            '(?<![\\p{L}\\d])minden\\s+(második|harmadik|negyedik|\\d+)\\.?\\s+($wdAltAll)(?![\\p{L}\\d])',
            unicode: true)
        .firstMatch(work);
    if (m != null) {
      final interval = switch (m.group(1)) {
        'második' => 2,
        'harmadik' => 3,
        'negyedik' => 4,
        _ => int.parse(m.group(1)!),
      };
      final wd = _weekdays[m.group(2)]!;
      recurrence = RecurrenceRule(freq: 'weekly', interval: interval, weekday: wd);
      var delta = (wd - reference.weekday) % 7;
      recurrenceFirstDate = _dayStart(reference).add(Duration(days: delta));
      cut(m);
    }
    // minden hétfőn
    if (recurrence == null) {
      m = RegExp('(?<![\\p{L}\\d])minden\\s+($wdAltAll)(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final wd = _weekdays[m.group(1)]!;
        recurrence = RecurrenceRule(freq: 'weekly', weekday: wd);
        final delta = (wd - reference.weekday) % 7;
        recurrenceFirstDate = _dayStart(reference).add(Duration(days: delta));
        cut(m);
      }
    }
    // naponta / minden nap / kétnaponta
    if (recurrence == null) {
      m = RegExp(r'(?<![\p{L}\d])(naponta|minden\s+nap|kétnaponta)(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        recurrence = RecurrenceRule(
            freq: 'daily', interval: m.group(1) == 'kétnaponta' ? 2 : 1);
        recurrenceFirstDate = _dayStart(reference);
        cut(m);
      }
    }
    // hetente / kéthetente
    if (recurrence == null) {
      m = RegExp(r'(?<![\p{L}\d])(hetente|kéthetente)(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        recurrence = RecurrenceRule(
            freq: 'weekly',
            interval: m.group(1) == 'kéthetente' ? 2 : 1,
            weekday: reference.weekday);
        recurrenceFirstDate = _dayStart(reference);
        cut(m);
      }
    }
    // havonta 1-jén / minden hónap 15-én
    if (recurrence == null) {
      m = RegExp(
              r'(?<![\p{L}\d])(?:havonta|minden\s+hónap(?:ban)?)\s+(\d{1,2})(?:-(?:jén|án|én|án)|-(?:je|ja))?(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final day = int.parse(m.group(1)!);
        recurrence = RecurrenceRule(freq: 'monthly', monthDay: day);
        var first = DateTime(reference.year, reference.month, day);
        if (first.isBefore(_dayStart(reference))) {
          first = DateTime(reference.year, reference.month + 1, day);
        }
        recurrenceFirstDate = first;
        cut(m);
      } else {
        m = RegExp(r'(?<![\p{L}\d])havonta(?![\p{L}\d])', unicode: true)
            .firstMatch(work);
        if (m != null) {
          recurrence =
              RecurrenceRule(freq: 'monthly', monthDay: reference.day);
          recurrenceFirstDate = _dayStart(reference);
          cut(m);
        }
      }
    }

    // ---- Időpont -------------------------------------------------------
    // Minden felismert idő-kifejezést kivágunk a szövegből, hogy a címben
    // soha ne maradjon benne. A sorrend: legkonkrétabb alak elöl.
    // Opcionális napszak-előtaggal és -kor/-ig végződéssel, számjeggyel
    // és szóalakkal is (egy..huszonnégy).
    const partAlt = r'(?:reggel|délelőtt|délután|este|éjjel|hajnalban)';
    const suffixAlt = r'(?:\s*-?\s*(?:kor|ig))?';

    int applyPart(int h, String? part) {
      if (part == null) return h;
      if ((part == 'délután' || part == 'este') && h < 12) return h + 12;
      if ((part == 'éjjel' || part == 'hajnalban') && h == 12) return 0;
      if (part == 'délelőtt' && h == 12) return 12;
      return h;
    }

    // 1) Óra:perc — 16:00-kor, 16.00, délután 4:30-kor, 4:30 délután
    m = RegExp(
            '(?<![\\p{L}\\d])(?:($partAlt)\\s+)?(\\d{1,2})[:.](\\d{2})$suffixAlt'
            '(?:\\s+($partAlt))?(?![\\p{L}\\d])',
            unicode: true)
        .firstMatch(work);
    if (m != null) {
      hour = applyPart(int.parse(m.group(2)!), m.group(1) ?? m.group(4));
      minute = int.parse(m.group(3)!);
      cut(m);
    }
    // 2) Fél/negyed/háromnegyed — fél 4-kor, délután fél négykor,
    //    negyed öt, háromnegyed hatkor
    if (hour == null) {
      m = RegExp(
              '(?<![\\p{L}\\d])(?:($partAlt)\\s+)?(háromnegyed|negyed|fél)\\s+'
              '($_numPattern)$suffixAlt(?:\\s+($partAlt))?(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final base = _numValue(m.group(3)!);
        minute = switch (m.group(2)) { 'fél' => 30, 'negyed' => 15, _ => 45 };
        hour = base - 1;
        final part = m.group(1) ?? m.group(4);
        if (part != null) {
          // „délután fél négy” = 15:30; „reggel fél nyolc” = 7:30.
          hour = applyPart(hour == 0 ? 12 : hour, part);
          if ((part == 'délután' || part == 'este') && hour < 12) hour += 12;
        } else if (hour < 7) {
          // Napszak nélkül a „fél négy” a köznyelvben délután fél négy.
          hour += 12;
        }
        cut(m);
      }
    }
    // 3) Napszak + óra — délután 4-kor, délután négykor, este 8,
    //    reggel 7-kor, este nyolc órakor, délután négy órakor
    if (hour == null) {
      m = RegExp(
              '(?<![\\p{L}\\d])($partAlt)\\s+($_numPattern)'
              '(?:\\s*óra(?:\\s*(?:kor|ig))?|\\s*-?\\s*(?:kor|ig)|h)?(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        hour = applyPart(_numValue(m.group(2)!), m.group(1));
        cut(m);
      }
    }
    // 4) Óra perc — 16 óra 30 perckor, négy óra harminc perckor
    if (hour == null) {
      m = RegExp(
              '(?<![\\p{L}\\d])($_numPattern)\\s*óra\\s+($_numPattern)\\s*perc'
              '(?:\\s*-?\\s*(?:kor|ig))?(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        hour = _numValue(m.group(1)!);
        minute = _numValue(m.group(2)!);
        cut(m);
      }
    }
    // 5) Sima óra — 16 órakor, négy órakor, 16-kor, négykor, 16h-kor,
    //    16h, tizenhat órakor, 16 óra
    if (hour == null) {
      m = RegExp(
              '(?<![\\p{L}\\d])($_numPattern)'
              '(?:\\s*órakor|\\s*óra|\\s*-\\s*kor|\\s+kor|kor|h\\s*-?\\s*kor|h)(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        hour = _numValue(m.group(1)!);
        cut(m);
      }
    }
    // 6) délben / éjfélkor / délután négykor-típusú maradék napszak
    if (hour == null) {
      m = RegExp(r'(?<![\p{L}\d])(délben|délkor|éjfélkor|éjfél)(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        hour = m.group(1)!.startsWith('dél') ? 12 : 0;
        cut(m);
      }
    }
    // 7) Napszak önmagában (délután → 15:00 feltételezés)
    if (hour == null) {
      m = RegExp(r'(?<![\p{L}\d])(reggel|délelőtt|délután|este)(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        hour = switch (m.group(1)) {
          'reggel' => 8,
          'délelőtt' => 10,
          'délután' => 15,
          _ => 19,
        };
        timeAssumed = true;
        cut(m);
      }
    }
    if (hour == null) {
      hour = 9;
      timeAssumed = true;
    }
    if (hour == 24) hour = 0;
    if (hour > 23) hour = 23;
    if (minute > 59) minute = 59;

    // Maradék idő-kifejezések kisöprése: ha a felhasználó kétszer mondta
    // („délután 4-kor, 16 órakor”), a második se maradjon a címben.
    final leftoverTime = RegExp(
        '(?<![\\p{L}\\d])(?:$partAlt\\s+)?(?:háromnegyed|negyed|fél)\\s+$_numPattern'
        '$suffixAlt(?![\\p{L}\\d])'
        '|(?<![\\p{L}\\d])(?:$partAlt\\s+)?\\d{1,2}[:.]\\d{2}$suffixAlt(?![\\p{L}\\d])'
        '|(?<![\\p{L}\\d])$partAlt\\s+$_numPattern'
        '(?:\\s*óra(?:\\s*(?:kor|ig))?|\\s*-?\\s*(?:kor|ig)|h)?(?![\\p{L}\\d])'
        '|(?<![\\p{L}\\d])$_numPattern\\s*óra(?:\\s+$_numPattern\\s*perc'
        '(?:\\s*-?\\s*(?:kor|ig))?|\\s*(?:kor|ig))?(?![\\p{L}\\d])'
        '|(?<![\\p{L}\\d])$_numPattern(?:\\s*-\\s*kor|kor|h\\s*-?\\s*kor)(?![\\p{L}\\d])'
        '|(?<![\\p{L}\\d])(?:délben|délkor|éjfélkor)(?![\\p{L}\\d])',
        unicode: true);
    var guard = 0;
    while (guard++ < 5) {
      final lm = leftoverTime.firstMatch(work);
      if (lm == null) break;
      work = work.replaceRange(lm.start, lm.end, ' ');
    }

    // ---- Dátum ---------------------------------------------------------
    // december 28-án / december 28. / 2026. december 28.
    final monthAlt = _months.keys.join('|');
    m = RegExp(
            '(?<![\\p{L}\\d])(?:(\\d{4})\\.?\\s+)?($monthAlt)\\s+(\\d{1,2})(?:\\.|-(?:án|én|a|e))?(?![\\p{L}\\d])',
            unicode: true)
        .firstMatch(work);
    if (m != null) {
      final year = m.group(1) != null ? int.parse(m.group(1)!) : reference.year;
      date = DateTime(year, _months[m.group(2)]!, int.parse(m.group(3)!));
      if (m.group(1) == null && date.isBefore(_dayStart(reference))) {
        date = DateTime(year + 1, date.month, date.day);
      }
      cut(m);
    }
    // 12.28. / 12.28-án
    if (date == null) {
      m = RegExp(
              r'(?<![\p{L}\d])(\d{1,2})\.(\d{1,2})(?:\.|-(?:án|én))?(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final mo = int.parse(m.group(1)!);
        final d = int.parse(m.group(2)!);
        if (mo >= 1 && mo <= 12 && d >= 1 && d <= 31) {
          date = DateTime(reference.year, mo, d);
          if (date.isBefore(_dayStart(reference))) {
            date = DateTime(reference.year + 1, mo, d);
          }
          cut(m);
        }
      }
    }
    // relatív napok
    if (date == null) {
      final rel = <String, int>{
        'holnapután': 2,
        'holnap': 1,
        'ma': 0,
      };
      for (final e in rel.entries) {
        m = RegExp('(?<![\\p{L}\\d])${e.key}(?![\\p{L}\\d])', unicode: true)
            .firstMatch(work);
        if (m != null) {
          date = _dayStart(reference).add(Duration(days: e.value));
          cut(m);
          break;
        }
      }
    }
    // hét napja, opcionális „jövő héten” előtaggal
    if (date == null) {
      var nextWeek = false;
      final jovo =
          RegExp(r'(?<![\p{L}\d])jövő\s+héten(?![\p{L}\d])', unicode: true)
              .firstMatch(work);
      final wdAlt = _weekdays.keys.join('|');
      m = RegExp('(?<![\\p{L}\\d])($wdAlt)(?![\\p{L}\\d])', unicode: true)
          .firstMatch(work);
      if (m != null) {
        final target = _weekdays[m.group(1)]!;
        var delta = (target - reference.weekday) % 7;
        if (jovo != null) {
          nextWeek = true;
          // A jövő hét azonos napja: a következő előfordulás, ha az már
          // a jövő hétre esik; különben +7 nap.
          if (delta == 0) delta = 7;
          final candidate = _dayStart(reference).add(Duration(days: delta));
          final thisWeekEnd =
              _dayStart(reference).add(Duration(days: 7 - reference.weekday));
          date = candidate.isAfter(thisWeekEnd)
              ? candidate
              : candidate.add(const Duration(days: 7));
        } else {
          // Azonos nap: ma, ha az időpont még előttünk van, különben +7.
          if (delta == 0 &&
              (hour < reference.hour ||
                  (hour == reference.hour && minute <= reference.minute))) {
            delta = 7;
          }
          date = _dayStart(reference).add(Duration(days: delta));
        }
        cut(m);
        if (nextWeek && jovo != null) {
          final j2 =
              RegExp(r'(?<![\p{L}\d])jövő\s+héten(?![\p{L}\d])', unicode: true)
                  .firstMatch(work);
          if (j2 != null) cut(j2);
        }
      }
    }
    if (date == null && recurrenceFirstDate != null) {
      date = recurrenceFirstDate;
      // Ha a mai alkalom időpontja már elmúlt, a következő alkalom jön.
      final at = DateTime(date.year, date.month, date.day, hour, minute);
      if (!at.isAfter(reference) && recurrence != null) {
        final next = recurrence.nextAfter(at);
        date = _dayStart(next);
      }
    }
    if (date == null) {
      dateAssumed = true;
      final todayAt = DateTime(
          reference.year, reference.month, reference.day, hour, minute);
      date = todayAt.isAfter(reference)
          ? _dayStart(reference)
          : _dayStart(reference).add(const Duration(days: 1));
    }

    // ---- Helyszín ------------------------------------------------------
    // Cím-szerű minta: „Fő utca 12", „Kossuth tér 3. alatt",
    // „Petőfi Sándor utcában 5", opcionális település előtte/utána.
    m = RegExp(
            r'(?<![\p{L}\d])([\p{L}][\p{L}\-]*(?:\s+[\p{L}][\p{L}\-]*){0,2}\s+(?:utca|utcában|utcába|út|úton|útján|tér|téren|térre|körút|körúton|sétány|sétányon|köz|közben|rakpart|rakparton)(?:\s+\d{1,4}(?:\s*[/\-]\s*[\p{L}\d]{1,3})?\.?)?(?:\s+(?:alatt|szám alatt))?)(?![\p{L}\d])',
            unicode: true)
        .firstMatch(work);
    if (m != null &&
        RegExp(r'\d|utca|tér|körút|sétány|rakpart|köz').hasMatch(m.group(1)!)) {
      var addr = _restoreCase(original, m.group(1)!);
      addr = addr
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])utcában(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'utca')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])utcába(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'utca')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])téren(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'tér')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])térre(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'tér')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])úton(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'út')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])körúton(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'körút')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])sétányon(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'sétány')
          .replaceAll(
              RegExp(r'(?<![\p{L}\d])rakparton(?![\p{L}\d])',
                  caseSensitive: false, unicode: true),
              'rakpart')
          .replaceAll(RegExp(r'\s+alatt$'), '');
      location = addr[0].toUpperCase() + addr.substring(1);
      locationUncertain = true;
      cut(m);
    }

    // Település + helymegjelölés együtt: „Pesterzsébet városközpont”,
    // „Budapest belváros”, „Dunakeszi központjában” — a teljes hely
    // maradjon, ne csak a megjelölés.
    if (location == null) {
      const descriptors = [
        'városközpont',
        'bevásárlóközpont',
        'vasútállomás',
        'buszpályaudvar',
        'buszmegálló',
        'belváros',
        'külváros',
        'központ',
        'főtér',
        'pályaudvar',
        'állomás',
        'repülőtér',
        'temető',
        'kórház',
        'rendelő',
        'iskola',
        'óvoda',
        'egyetem',
        'templom',
        'mozi',
        'színház',
        'étterem',
        'kávézó',
        'gyógyszertár',
        'könyvtár',
        'uszoda',
        'edzőterem',
        'konditerem',
        'pláza',
        'piac',
        'park',
        'posta',
        'bank',
        'bolt',
        'iroda',
      ];
      final descAlt = descriptors.join('|');
      // „Pesterzsébet városközpont” / „Pesterzsébeten a városközpontban”
      m = RegExp(
              '(?<![\\p{L}\\d])([\\p{L}][\\p{L}\\-]*)\\s+(?:a\\s+|az\\s+)?'
              '($descAlt)(ban|ben|ba|be|on|en|ön|nál|nél|hoz|hez|höz|ra|re|ról|ről)?(?![\\p{L}\\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final cityTok = _restoreCase(original, m.group(1)!);
        final isProper = cityTok.isNotEmpty &&
            cityTok[0] == cityTok[0].toUpperCase() &&
            cityTok[0] != cityTok[0].toLowerCase();
        final suffix = _placeSuffix(m.group(1)!);
        const strongDesc = {
          'városközpont',
          'belváros',
          'külváros',
          'központ',
          'főtér',
          'vasútállomás',
          'buszpályaudvar',
          'bevásárlóközpont',
        };
        // Gyenge megjelölésnél (piac, iskola) csak ragos alakkal vagy
        // ragos településsel fogadjuk el, különben cím-szó lehet.
        final descOk = strongDesc.contains(m.group(2)) ||
            m.group(3) != null ||
            suffix != null;
        if (descOk && (isProper || suffix != null)) {
          final city = suffix != null && !isProper
              ? _stripSuffixDisplay(cityTok, suffix)
              : (suffix != null
                  ? _stripSuffixDisplay(cityTok, suffix)
                  : cityTok);
          location = '$city, ${m.group(2)}';
          locationUncertain = !isProper;
          cut(m);
        }
      }
      // Fordított sorrend: „városközpont Pesterzsébeten”
      if (location == null) {
        m = RegExp(
                '(?<![\\p{L}\\d])(városközpont|belváros|központ|főtér)(?:ban|ben|on|en|ön)?\\s+'
                '([\\p{L}][\\p{L}\\-]*(?:ban|ben|on|en|ön|n))(?![\\p{L}\\d])',
                unicode: true)
            .firstMatch(work);
        if (m != null) {
          final cityTok = _restoreCase(original, m.group(2)!);
          final suffix = _placeSuffix(m.group(2)!);
          if (suffix != null) {
            location = '${_stripSuffixDisplay(cityTok, suffix)}, ${m.group(1)}';
            cut(m);
          }
        }
      }
    }

    // Összetett hely: „Budapesten a Mammutban", „Dunakeszin a rendelőben".
    if (location == null) {
      m = RegExp(
              r'(?<![\p{L}\d])([\p{L}][\p{L}\-]*(?:ban|ben|on|en|ön|n))\s+(?:a|az)\s+([\p{L}][\p{L}\-]*(?:ban|ben|on|en|ön|nál|nél|hoz|hez|höz))(?![\p{L}\d])',
              unicode: true)
          .firstMatch(work);
      if (m != null) {
        final cityTok = _restoreCase(original, m.group(1)!);
        final citySuffix = _placeSuffix(m.group(1)!);
        final innerTok = _restoreCase(original, m.group(2)!);
        final innerSuffix = _placeSuffix(m.group(2)!);
        if (citySuffix != null && innerSuffix != null) {
          final city = _stripSuffixDisplay(cityTok, citySuffix);
          var inner = _knownPlaces[m.group(2)] ??
              _stripSuffixDisplay(innerTok, innerSuffix);
          inner = inner[0].toUpperCase() + inner.substring(1);
          location = '$city, $inner';
          locationUncertain = cityTok[0] == cityTok[0].toLowerCase();
          cut(m);
        }
      }
    }

    // Ismert kifejezések; ha mellette település is szerepel
    // („anyuéknál Budapesten"), azt is hozzávesszük és kivágjuk.
    if (location == null) {
      for (final e in _knownPlaces.entries) {
        m = RegExp('(?<![\\p{L}\\d])${RegExp.escape(e.key)}(?![\\p{L}\\d])',
                unicode: true)
            .firstMatch(work);
        if (m != null) {
          location = e.value;
          cut(m);
          final city = _takeProperPlace(work, original);
          if (city != null) {
            location = '$location, ${city.$1}';
            work = work.replaceRange(city.$2, city.$3, ' ');
          }
          break;
        }
      }
    }

    // Helynév helyhatározó raggal: Dunakeszin, Budapesten, Szegeden,
    // Debrecenben, fogorvoshoz-típus.
    if (location == null) {
      final found = _takeProperPlace(work, original, allowCommon: true);
      if (found != null) {
        location = found.$1;
        locationUncertain = found.$4;
        work = work.replaceRange(found.$2, found.$3, ' ');
      }
    }
    // Cím mellé település, ha külön szerepelt („Dunakeszin, Fő utca 12").
    if (location != null && RegExp(r'\d').hasMatch(location)) {
      final city = _takeProperPlace(work, original);
      if (city != null && !location.contains(city.$1)) {
        location = '${city.$1}, $location';
        work = work.replaceRange(city.$2, city.$3, ' ');
      }
    }

    if (geofence && location == null) location = 'Otthon';

    // ---- Cím tisztítása ------------------------------------------------
    var title = work.replaceAll(RegExp(r'\s+'), ' ').trim();
    for (final f in _fillers) {
      title = title.replaceAll(
          RegExp('(?<![\\p{L}\\d])$f(?![\\p{L}\\d])', unicode: true), ' ');
    }
    title = title
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[,.\-–—\s]+|[,.\-–—\s]+$'), '')
        .trim();
    if (title.isEmpty) title = 'Teendő';
    title = title[0].toUpperCase() + title.substring(1);

    return ParsedTodo(
      title: title,
      when: DateTime(date.year, date.month, date.day, hour, minute),
      location: location,
      dateAssumed: dateAssumed,
      timeAssumed: timeAssumed,
      locationUncertain: locationUncertain,
      originalText: original,
      recurrence: recurrence,
      reminders: reminders,
      priority: priority,
      tags: tags,
      geofence: geofence,
    );
  }

  int _numValue(String s) => int.tryParse(s) ?? _numberWords[s] ?? 9;

  DateTime _dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Tulajdonnév jellegű, ragos helynév keresése a szövegben.
  /// Vissza: (megjelenítendő név, kezdőindex, végindex, bizonytalan-e).
  (String, int, int, bool)? _takeProperPlace(String work, String original,
      {bool allowCommon = false}) {
    final tokenRe = RegExp(r'[\p{L}][\p{L}\-]*', unicode: true);
    for (final t in tokenRe.allMatches(work)) {
      final token = t.group(0)!;
      if (token.length < 5) continue;
      if (_knownPlaces.containsKey(token)) continue;
      final suffix = _placeSuffix(token);
      if (suffix == null) continue;
      final stem = token.substring(0, token.length - suffix.length);
      if (stem.length < 3) continue;
      final restored = _restoreCase(original, token);
      final isProper = restored.isNotEmpty &&
          restored[0] == restored[0].toUpperCase() &&
          restored[0] != restored[0].toLowerCase();
      final strongSuffix = suffix == 'nál' ||
          suffix == 'nél' ||
          suffix == 'hoz' ||
          suffix == 'hez' ||
          suffix == 'höz' ||
          suffix == 'ban' ||
          suffix == 'ben';
      if (isProper || (allowCommon && strongSuffix)) {
        return (
          _stripSuffixDisplay(restored, suffix),
          t.start,
          t.end,
          !isProper
        );
      }
    }
    return null;
  }

  /// Helyhatározó rag felismerése; a rag alakját adja vissza vagy null-t.
  String? _placeSuffix(String token) {
    const suffixes = [
      'ban',
      'ben',
      'ból',
      'ből',
      'ról',
      'ről',
      'nál',
      'nél',
      'hoz',
      'hez',
      'höz',
      'ba',
      'be',
      'ra',
      're',
      'on',
      'en',
      'ön',
      'n',
    ];
    for (final s in suffixes) {
      if (token.endsWith(s) && token.length - s.length >= 3) {
        // Az -n/-on/-en/-ön csak magánhangzóra végződő tő után helynév
        // (Dunakeszi-n, Budapest-en); mássalhangzós tőnél melléknév gyanús.
        if (s == 'n' || s == 'on' || s == 'en' || s == 'ön') {
          final stem = token.substring(0, token.length - s.length);
          if (!RegExp(r'[aeiouöüáéíóőúű]$').hasMatch(stem) && s == 'n') {
            continue;
          }
        }
        return s;
      }
    }
    return null;
  }

  /// A megjelenítendő helynév: a ragot levágjuk, ahol ez biztonságos.
  String _stripSuffixDisplay(String token, String suffix) {
    // -nál/-nél esetén a teljes alak természetes (Anyuéknál).
    if (suffix == 'nál' || suffix == 'nél') return token;
    final stem = token.substring(0, token.length - suffix.length);
    return stem.isEmpty ? token : stem;
  }

  /// A kisbetűs találat eredeti írásmódjának visszaállítása.
  String _restoreCase(String original, String lower) {
    final idx = original.toLowerCase().indexOf(lower);
    if (idx < 0) {
      return lower[0].toUpperCase() + lower.substring(1);
    }
    return original.substring(idx, idx + lower.length);
  }
}
