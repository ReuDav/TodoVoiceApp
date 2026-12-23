/// Magyar nyelvű teendő-elemző.
///
/// Bemenet: szabad szöveg (hangfelismerésből vagy gépelve), pl.
/// „holnap délután 3-kor fogorvos Dunakeszin”.
/// Kimenet: teendő szövege, dátum-idő, helyszín, és bizonytalansági jelzések,
/// hogy a megerősítő képernyő a bizonytalan mezőket kiemelhesse.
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

  const ParsedTodo({
    required this.title,
    required this.when,
    required this.location,
    required this.dateAssumed,
    required this.timeAssumed,
    required this.locationUncertain,
    required this.originalText,
  });

  bool get hasUncertainty => dateAssumed || timeAssumed || locationUncertain;
}

class HuTodoParser {
  static const _months = {
    'január': 1, 'február': 2, 'március': 3, 'április': 4, 'május': 5,
    'június': 6, 'július': 7, 'augusztus': 8, 'szeptember': 9,
    'október': 10, 'november': 11, 'december': 12,
  };

  static const _weekdays = {
    'hétfő': DateTime.monday, 'hétfőn': DateTime.monday,
    'kedd': DateTime.tuesday, 'kedden': DateTime.tuesday,
    'szerda': DateTime.wednesday, 'szerdán': DateTime.wednesday,
    'csütörtök': DateTime.thursday, 'csütörtökön': DateTime.thursday,
    'péntek': DateTime.friday, 'pénteken': DateTime.friday,
    'szombat': DateTime.saturday, 'szombaton': DateTime.saturday,
    'vasárnap': DateTime.sunday,
  };

  static const _numberWords = {
    'egy': 1, 'kettő': 2, 'két': 2, 'három': 3, 'négy': 4, 'öt': 5,
    'hat': 6, 'hét': 7, 'nyolc': 8, 'kilenc': 9, 'tíz': 10,
    'tizenegy': 11, 'tizenkettő': 12, 'tizenkét': 12,
  };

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
    'emlékeztess', 'emlékeztessél', 'tedd be', 'írd fel', 'írd be',
    'jegyzeteld fel', 'kérlek', 'légy szíves', 'hogy', 'arra', 'azt',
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

    String cut(Match m) {
      final removed = work.substring(m.start, m.end);
      work = work.replaceRange(m.start, m.end, ' ');
      return removed.trim();
    }

    // ---- Időpont -------------------------------------------------------
    // 18:30, 18.30, opcionális -kor/-ig végződéssel
    var m = RegExp(r'\b(\d{1,2})[:.](\d{2})(?:-?(?:kor|ig))?\b').firstMatch(work);
    if (m != null) {
      hour = int.parse(m.group(1)!);
      minute = int.parse(m.group(2)!);
      cut(m);
    }
    // fél 4 / negyed 4 / háromnegyed 4 (számmal vagy szóval)
    if (hour == null) {
      m = RegExp(
              r'\b(háromnegyed|negyed|fél)\s+(\d{1,2}|egy|kettő|két|három|négy|öt|hat|hét|nyolc|kilenc|tíz|tizenegy|tizenkettő)(?:-?(?:kor|ig))?\b')
          .firstMatch(work);
      if (m != null) {
        final base = _numValue(m.group(2)!);
        final frac = m.group(1)!;
        if (frac == 'fél') {
          hour = base - 1;
          minute = 30;
        } else if (frac == 'negyed') {
          hour = base - 1;
          minute = 15;
        } else {
          hour = base - 1;
          minute = 45;
        }
        // Napszak nélkül a „fél négy” a köznyelvben délután fél négy.
        if (hour < 7 &&
            !RegExp(r'\b(reggel|éjjel|hajnalban)\b').hasMatch(work)) {
          hour += 12;
        }
        cut(m);
      }
    }
    // napszak + óra: délután 3-kor, este hétkor, reggel 8 órakor
    if (hour == null) {
      m = RegExp(
              r'\b(reggel|délelőtt|délután|este|éjjel)\s+(\d{1,2}|egy|kettő|két|három|négy|öt|hat|hét|nyolc|kilenc|tíz|tizenegy|tizenkettő)(?:\s*óra(?:kor)?|-?(?:kor|ig))?\b')
          .firstMatch(work);
      if (m != null) {
        hour = _numValue(m.group(2)!);
        final part = m.group(1)!;
        if ((part == 'délután' || part == 'este') && hour < 12) hour += 12;
        if (part == 'éjjel' && hour == 12) hour = 0;
        cut(m);
      }
    }
    // sima óra: 3-kor, 15 órakor, hétkor
    if (hour == null) {
      m = RegExp(
              r'\b(\d{1,2})\s*(?:órakor|óra|-kor)\b|\b(egy|kettő|három|négy|öt|hat|hét|nyolc|kilenc|tíz|tizenegy|tizenkettő)kor\b')
          .firstMatch(work);
      if (m != null) {
        hour = m.group(1) != null
            ? int.parse(m.group(1)!)
            : _numValue(m.group(2)!);
        cut(m);
      }
    }
    // délben / éjfélkor
    if (hour == null) {
      m = RegExp(r'\b(délben|éjfélkor|éjfél)\b').firstMatch(work);
      if (m != null) {
        hour = m.group(1) == 'délben' ? 12 : 0;
        cut(m);
      }
    }
    // napszak önmagában (délután → 15:00 feltételezés)
    if (hour == null) {
      m = RegExp(r'\b(reggel|délelőtt|délután|este)\b').firstMatch(work);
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
    if (hour > 23) hour = 23;

    // ---- Dátum ---------------------------------------------------------
    // december 28-án / december 28. / 2026. december 28.
    final monthAlt = _months.keys.join('|');
    m = RegExp(
            '\\b(?:(\\d{4})\\.?\\s+)?($monthAlt)\\s+(\\d{1,2})(?:\\.|-(?:án|én|a|e))?\\b')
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
      m = RegExp(r'\b(\d{1,2})\.(\d{1,2})(?:\.|-(?:án|én))?\b')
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
        m = RegExp('\\b${e.key}\\b').firstMatch(work);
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
      final jovo = RegExp(r'\bjövő\s+héten\b').firstMatch(work);
      final wdAlt = _weekdays.keys.join('|');
      m = RegExp('\\b($wdAlt)\\b').firstMatch(work);
      if (m != null) {
        final target = _weekdays[m.group(1)]!;
        var delta = (target - reference.weekday) % 7;
        if (jovo != null) {
          nextWeek = true;
          // A jövő hét azonos napja: a következő előfordulás, ha az már
          // a jövő hétre esik; különben +7 nap.
          if (delta == 0) delta = 7;
          final candidate = _dayStart(reference).add(Duration(days: delta));
          final thisWeekEnd = _dayStart(reference)
              .add(Duration(days: 7 - reference.weekday));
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
          final j2 = RegExp(r'\bjövő\s+héten\b').firstMatch(work);
          if (j2 != null) cut(j2);
        }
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
            r'\b([\p{L}][\p{L}\-]*(?:\s+[\p{L}][\p{L}\-]*){0,2}\s+(?:utca|utcában|utcába|út|úton|útján|tér|téren|térre|körút|körúton|sétány|sétányon|köz|közben|rakpart|rakparton)(?:\s+\d{1,4}(?:\s*[/\-]\s*[\p{L}\d]{1,3})?\.?)?(?:\s+(?:alatt|szám alatt))?)\b',
            unicode: true)
        .firstMatch(work);
    if (m != null && RegExp(r'\d|utca|tér|körút|sétány|rakpart|köz').hasMatch(m.group(1)!)) {
      var addr = _restoreCase(original, m.group(1)!);
      addr = addr
          .replaceAll(RegExp(r'\butcában\b', caseSensitive: false), 'utca')
          .replaceAll(RegExp(r'\butcába\b', caseSensitive: false), 'utca')
          .replaceAll(RegExp(r'\btéren\b', caseSensitive: false), 'tér')
          .replaceAll(RegExp(r'\btérre\b', caseSensitive: false), 'tér')
          .replaceAll(RegExp(r'\búton\b', caseSensitive: false), 'út')
          .replaceAll(RegExp(r'\bkörúton\b', caseSensitive: false), 'körút')
          .replaceAll(RegExp(r'\bsétányon\b', caseSensitive: false), 'sétány')
          .replaceAll(RegExp(r'\brakparton\b', caseSensitive: false), 'rakpart')
          .replaceAll(RegExp(r'\s+alatt$'), '');
      location = addr[0].toUpperCase() + addr.substring(1);
      locationUncertain = true;
      cut(m);
    }

    // Összetett hely: „Budapesten a Mammutban", „Dunakeszin a rendelőben".
    if (location == null) {
      m = RegExp(
              r'\b([\p{L}][\p{L}\-]*(?:ban|ben|on|en|ön|n))\s+(?:a|az)\s+([\p{L}][\p{L}\-]*(?:ban|ben|on|en|ön|nál|nél|hoz|hez|höz))\b',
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
        m = RegExp('\\b${RegExp.escape(e.key)}\\b').firstMatch(work);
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

    // ---- Cím tisztítása ------------------------------------------------
    var title = work.replaceAll(RegExp(r'\s+'), ' ').trim();
    for (final f in _fillers) {
      title = title.replaceAll(RegExp('\\b$f\\b'), ' ');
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
    );
  }

  int _numValue(String s) =>
      int.tryParse(s) ?? _numberWords[s] ?? 9;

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
      'ban', 'ben', 'ból', 'ből', 'ról', 'ről', 'nál', 'nél',
      'hoz', 'hez', 'höz', 'ba', 'be', 'ra', 're', 'on', 'en', 'ön', 'n',
    ];
    for (final s in suffixes) {
      if (token.endsWith(s) && token.length - s.length >= 3) {
        // Az -n/-on/-en/-ön csak magánhangzóra végződő tő után helynév
        // (Dunakeszi-n, Budapest-en); mássalhangzós tőnél melléknév gyanús.
        if (s == 'n' || s == 'on' || s == 'en' || s == 'ön') {
          final stem = token.substring(0, token.length - s.length);
          if (!RegExp(r'[aeiouöüáéíóőúű]$').hasMatch(stem) &&
              s == 'n') {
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
