import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'screens/home_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('hu_HU');
  runApp(const HangTeendoApp());
}

class HangTeendoApp extends StatelessWidget {
  const HangTeendoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HangTeendő',
      debugShowCheckedModeBanner: false,
      theme: AppTokens.light(),
      darkTheme: AppTokens.dark(),
      themeMode: ThemeMode.system,
      locale: const Locale('hu'),
      supportedLocales: const [Locale('hu'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3),
          ),
          child: child!,
        );
      },
      home: const HomeScreen(),
    );
  }
}
