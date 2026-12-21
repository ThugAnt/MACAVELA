import 'package:flutter/material.dart';

/// Dribbble üslublu premium dark tema üçün rənglər və dekorasiyalar.
class LuxuryColors {
  static const background = Color(0xFF090C0F);
  static const backgroundAlt = Color(0xFF102356);
  static const surface = Color(0xFF151B2E);
  static const card = Color(0x14FFFFFF); // ~8% ağ
  static const cardBorder = Color(0x1FFFFFFF); // ~12% ağ
  static const primary = Colors.white;
  static const onPrimary = Colors.black;
  static const accent = Color(0xFF4764A5);
  static const muted = Color(0xFF9DA4BC);
  static const danger = Color(0xFFE5484D);
}

/// Arxa fon gradienti.
class LuxuryGradient {
  static const background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [LuxuryColors.background, LuxuryColors.backgroundAlt],
  );
}

/// Şüşə (glassmorphism) konteyner dekorasiyası.
BoxDecoration glassDecoration({
  double radius = 20,
  Color? fill,
  Color? border,
}) {
  return BoxDecoration(
    color: fill ?? LuxuryColors.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border ?? LuxuryColors.cardBorder),
    boxShadow: const [
      BoxShadow(
        color: Color(0x33000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );
}

/// Premium dark tema.
ThemeData luxuryDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: LuxuryColors.accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: LuxuryColors.primary,
    onPrimary: LuxuryColors.onPrimary,
    secondary: LuxuryColors.accent,
    onSecondary: Colors.white,
    surface: LuxuryColors.surface,
    onSurface: Colors.white,
    background: LuxuryColors.background,
    onBackground: Colors.white,
    error: LuxuryColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    cardTheme: CardThemeData(
      color: LuxuryColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: LuxuryColors.cardBorder),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: LuxuryColors.card,
      indicatorColor: LuxuryColors.primary,
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(color: Colors.white, fontSize: 12),
      ),
      iconTheme: WidgetStateProperty.all(
        const IconThemeData(color: Colors.white),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: LuxuryColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LuxuryColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LuxuryColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LuxuryColors.primary),
      ),
      labelStyle: const TextStyle(color: LuxuryColors.muted),
      hintStyle: const TextStyle(color: LuxuryColors.muted),
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(color: Colors.white),
      bodyLarge: TextStyle(color: Colors.white),
      titleMedium: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      titleLarge: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
    ),
    dividerColor: LuxuryColors.cardBorder,
  );
}

/// Şüşə konteyner widget-ı.
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding,
    this.margin,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: glassDecoration(radius: radius),
      child: child,
    );
  }
}
