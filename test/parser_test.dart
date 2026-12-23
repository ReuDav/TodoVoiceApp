import 'package:flutter_test/flutter_test.dart';
import 'package:hangteendo/parser/hu_parser.dart';

void main() {
  final parser = HuTodoParser();
  // 2026. december 23. szerda, 14:00
  final now = DateTime(2026, 12, 23, 14, 0);

  group('HuTodoParser', () {
    test('holnap délután 3-kor fogorvos Dunakeszin', () {
      final r = parser.parse('holnap délután 3-kor fogorvos Dunakeszin',
          now: now);
      expect(r.when, DateTime(2026, 12, 24, 15, 0));
      expect(r.location, 'Dunakeszi');
      expect(r.title.toLowerCase(), contains('fogorvos'));
      expect(r.dateAssumed, isFalse);
      expect(r.timeAssumed, isFalse);
    });

    test('pénteken 10 órakor meeting az irodában', () {
      final r = parser.parse('pénteken 10 órakor meeting az irodában',
          now: now);
      expect(r.when, DateTime(2026, 12, 25, 10, 0));
      expect(r.location, 'Iroda');
      expect(r.title.toLowerCase(), contains('meeting'));
    });

    test('december 28-án 18:30-kor vacsora anyuéknál Budapesten', () {
      final r = parser.parse(
          'december 28-án 18:30-kor vacsora anyuéknál Budapesten',
          now: now);
      expect(r.when, DateTime(2026, 12, 28, 18, 30));
      expect(r.location, isNotNull);
      expect(r.title.toLowerCase(), contains('vacsora'));
    });

    test('ma este hétkor edzés', () {
      final r = parser.parse('ma este hétkor edzés', now: now);
      expect(r.when, DateTime(2026, 12, 23, 19, 0));
      expect(r.title.toLowerCase(), contains('edzés'));
    });

    test('holnapután reggel 8-kor vonat Szegeden', () {
      final r = parser.parse('holnapután reggel 8-kor vonat Szegeden',
          now: now);
      expect(r.when, DateTime(2026, 12, 25, 8, 0));
      expect(r.location, 'Szeged');
    });

    test('fél négykor telefonhívás', () {
      final r = parser.parse('holnap fél négykor telefonhívás', now: now);
      expect(r.when, DateTime(2026, 12, 24, 15, 30));
    });

    test('délben ebéd otthon', () {
      final r = parser.parse('holnap délben ebéd otthon', now: now);
      expect(r.when, DateTime(2026, 12, 24, 12, 0));
      expect(r.location, 'Otthon');
    });

    test('csak teendő: dátum és idő feltételezett', () {
      final r = parser.parse('bevásárlás', now: now);
      expect(r.dateAssumed, isTrue);
      expect(r.timeAssumed, isTrue);
      expect(r.when.hour, 9);
      // 14:00-kor a mai 9:00 már elmúlt, ezért holnap.
      expect(r.when.day, 24);
    });

    test('jövő héten pénteken 9 órakor prezentáció', () {
      final r = parser.parse('jövő héten pénteken 9 órakor prezentáció',
          now: now);
      // 2026. dec. 23. szerda; jövő hét péntek = jan. 1.
      expect(r.when, DateTime(2027, 1, 1, 9, 0));
    });

    test('szombaton 11 órakor piac Debrecenben', () {
      final r = parser.parse('szombaton 11 órakor piac Debrecenben',
          now: now);
      expect(r.when, DateTime(2026, 12, 26, 11, 0));
      expect(r.location, 'Debrecen');
    });

    test('emlékeztess töltelékszó eltávolítva', () {
      final r = parser.parse(
          'emlékeztess holnap 10 órakor hogy felhívjam anyát',
          now: now);
      expect(r.when, DateTime(2026, 12, 24, 10, 0));
      expect(r.title.toLowerCase(), isNot(contains('emlékeztess')));
    });
    test('intézmény: holnap 9 órakor kontroll fogorvosnál', () {
      final r = parser.parse('holnap 9 órakor kontroll fogorvosnál', now: now);
      expect(r.location, 'Fogorvos');
      expect(r.title.toLowerCase(), contains('kontroll'));
      expect(r.title.toLowerCase(), isNot(contains('fogorvosnál')));
    });

    test('orvoshoz, iskolában, munkahelyen', () {
      expect(parser.parse('holnap 8 órakor megyek orvoshoz', now: now).location,
          'Orvos');
      expect(
          parser.parse('holnap 8 órakor szülői iskolában', now: now).location,
          'Iskola');
      expect(
          parser.parse('holnap 8 órakor értekezlet munkahelyen', now: now)
              .location,
          'Munkahely');
    });

    test('cím házszámmal: Fő utca 12', () {
      final r = parser.parse(
          'holnap 10 órakor csomagfelvétel Dunakeszin, Fő utca 12',
          now: now);
      expect(r.location, contains('Fő utca 12'));
      expect(r.location, contains('Dunakeszi'));
      expect(r.title.toLowerCase(), isNot(contains('fő utca')));
    });

    test('összetett hely: Budapesten a Mammutban', () {
      final r = parser.parse(
          'szombaton 11 órakor találkozó Budapesten a Mammutban',
          now: now);
      expect(r.location, 'Budapest, Mammut');
      expect(r.title.toLowerCase(), contains('találkozó'));
      expect(r.title.toLowerCase(), isNot(contains('mammut')));
    });

    test('anyuéknál településsel együtt', () {
      final r = parser.parse(
          'december 28-án 18:30-kor vacsora anyuéknál Budapesten',
          now: now);
      expect(r.location, 'Anyuéknál, Budapest');
    });

    test('ragos helynevek: -hoz, -nál, -ben', () {
      expect(parser.parse('holnap 9 órakor utazás Szegedhez', now: now).location,
          'Szeged');
      expect(parser.parse('holnap 9 órakor ebéd Kovácséknál', now: now).location,
          'Kovácséknál');
      expect(parser.parse('holnap 9 órakor konferencia Debrecenben', now: now)
          .location, 'Debrecen');
    });

    test('helyszín nélkül location null', () {
      final r = parser.parse('holnap 9 órakor bevásárlás', now: now);
      expect(r.location, isNull);
    });

  });
}
