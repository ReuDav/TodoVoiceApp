import 'package:flutter/material.dart';

/// Design tokenek a közösen gyűjtött elvek szerint:
/// - egy accent szín, 60–30–10 arány, accent legfeljebb 3 elemen
/// - szürkék ~4% accent-hue-val árnyalva (indigó felé)
/// - 1px keret + minimális árnyék, mélység 3 háttérértékből
/// - dark mode: #121212 alap, 87% fehér szöveg, világosabb = közelebb
/// - sugárcsalád: kártya 24, mező/gomb 12, pill = magasság/2
/// - 8px grid: 24/16/8 ritmus
class AppTokens {
  static const accentLight = Color(0xFF4F46E5); // indigó
  static const accentDark = Color(0xFFA5B4FC); // világosítva kontraszthoz
  static const danger = Color(0xFFDC2626); // csak destruktív műveletre

  static const radiusCard = 24.0;
  static const radiusField = 12.0;
  static const spaceS = 8.0;
  static const spaceM = 16.0;
  static const spaceL = 24.0;

  static const shadowCard = [
    BoxShadow(color: Color(0x0F000000), offset: Offset(0, 1), blurRadius: 2),
  ];

  static ThemeData light() {
    const bg = Color(0xFFF7F7FA); // 60%
    const surface = Color(0xFFFFFFFF); // 30% felület
    const surface2 = Color(0xFFECECF3);
    const text = Color(0xDE14141C); // 87%
    const text2 = Color(0x9914141C); // 60%
    const border = Color(0x1F14141C);
    return _base(
      brightness: Brightness.light,
      bg: bg,
      surface: surface,
      surface2: surface2,
      text: text,
      text2: text2,
      border: border,
      accent: accentLight,
      onAccent: Colors.white,
    );
  }

  static ThemeData dark() {
    const bg = Color(0xFF121212); // nem tiszta fekete
    const surface = Color(0xFF1C1C22); // világosabb = közelebb
    const surface2 = Color(0xFF26262E);
    const text = Color(0xDEFFFFFF); // 87% fehér
    const text2 = Color(0x99FFFFFF);
    const border = Color(0x14FFFFFF); // 1px, 8% fehér
    return _base(
      brightness: Brightness.dark,
      bg: bg,
      surface: surface,
      surface2: surface2,
      text: text,
      text2: text2,
      border: border,
      accent: accentDark,
      onAccent: const Color(0xFF14141C),
    );
  }

  static ThemeData _base({
    required Brightness brightness,
    required Color bg,
    required Color surface,
    required Color surface2,
    required Color text,
    required Color text2,
    required Color border,
    required Color accent,
    required Color onAccent,
  }) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      error: danger,
      onError: Colors.white,
      surface: surface,
      onSurface: text,
      surfaceContainerHighest: surface2,
      outline: border,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      // Egy fontcsalád, három szövegszint, tabular számok.
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w700,
          color: text,
          fontFeatures: const [FontFeature.tabularFigures()],
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: text,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: text),
        bodyMedium: TextStyle(fontSize: 15, color: text2),
        labelSmall: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: text2,
          letterSpacing: 0.4,
        ),
      ),
      // Egy primary gomb: 48px, pill, ige + tárgy felirat.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          side: BorderSide(color: border, width: 1),
          foregroundColor: text,
          textStyle: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      // Mező: 56px, 12 sugár, 16px szöveg (Safari-zoom elkerülése mobilon is).
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusField),
          borderSide: BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusField),
          borderSide: BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusField),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        hintStyle: TextStyle(fontSize: 16, color: text2),
      ),
      // Tooltip: 400 ms késleltetés, 8px távolság.
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        verticalOffset: 8,
        decoration: BoxDecoration(
          color: surface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
        ),
        textStyle: TextStyle(fontSize: 13, color: text),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surface2,
        contentTextStyle: TextStyle(fontSize: 15, color: text),
        actionTextColor: accent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusField),
        ),
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    );
  }
}

/// Kártya: 1px keret + minimális árnyék, 24 sugár.
/// Belső elem sugara = 24 − padding (koncentrikus sarkok).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.spaceM),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTokens.radiusCard),
        border: Border.all(color: scheme.outline, width: 1),
        boxShadow: AppTokens.shadowCard,
      ),
      child: child,
    );
  }
}
