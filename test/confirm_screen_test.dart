import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hangteendo/models/todo_item.dart';
import 'package:hangteendo/parser/hu_parser.dart';
import 'package:hangteendo/screens/confirm_screen.dart';
import 'package:hangteendo/theme.dart';
import 'package:intl/date_symbol_data_local.dart';

Widget _app(Widget home) => MaterialApp(
      theme: AppTokens.dark(),
      locale: const Locale('hu'),
      supportedLocales: const [Locale('hu'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

void main() {
  setUpAll(() async => initializeDateFormatting('hu_HU'));

  testWidgets('teljes dátum látszik, helyszín segítő szöveg nem vágódik',
      (tester) async {
    await tester.pumpWidget(_app(ConfirmScreen(
      parsed: ParsedTodo(
        title: 'Mézeskalács zabálás karácsony',
        when: DateTime(2026, 12, 25, 9),
        location: null,
        dateAssumed: false,
        timeAssumed: false,
        locationUncertain: false,
        originalText: 'holnapután reggel 9:00-kor mézeskalács zabálás',
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.textContaining('2026. december 25.'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('A helyszínt nem hallottam ki, add meg itt.'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('szerkesztés mód: módosítás feliratok', (tester) async {
    await tester.pumpWidget(_app(ConfirmScreen.edit(TodoItem(
      id: '1',
      title: 'Fogorvos',
      when: DateTime(2026, 12, 28, 15),
      location: 'Dunakeszi',
      calendarEventId: 'evt1',
    ))));
    await tester.pumpAndSettle();
    expect(find.text('Teendő módosítása'), findsOneWidget);
    expect(find.text('Dunakeszi'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Módosítás mentése'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Módosítás mentése'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
