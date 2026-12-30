import 'dart:ui';

import 'package:flutter/material.dart';

/// Tema palitrası — tünd (dark) və açıq (light) rejim üçün semantik tokenlər.
class LuxuryPalette {
  const LuxuryPalette({
    required this.brightness,
    required this.backgroundTop,
    required this.backgroundMid,
    required this.backgroundBottom,
    required this.surface,
    required this.surfaceHigh,
    required this.cardGlass,
    required this.cardGlassStrong,
    required this.cardBorder,
    required this.gold,
    required this.goldSoft,
    required this.goldDeep,
    required this.onGold,
    required this.textPrimary,
    required this.textSecondary,
    required this.muted,
    required this.mutedDark,
    required this.icon,
    required this.danger,
    required this.success,
    required this.warning,
    required this.info,
    required this.mapAccent,
    required this.inputFill,
    required this.divider,
    required this.shadow,
    required this.glowGold,
    required this.glowBlue,
    required this.navyCardA,
    required this.navyCardB,
    required this.navyCardC,
    required this.cardText,
    required this.cardMuted,
  });

  final Brightness brightness;
  final Color backgroundTop;
  final Color backgroundMid;
  final Color backgroundBottom;
  final Color surface;
  final Color surfaceHigh;

  /// Şüşə kartın yarımşəffaf doldurması (blur ilə birlikdə).
  final Color cardGlass;

  /// Naviqasiya və modal panellər üçün daha sıx şüşə.
  final Color cardGlassStrong;
  final Color cardBorder;
  final Color gold;
  final Color goldSoft;
  final Color goldDeep;
  final Color onGold;
  final Color textPrimary;
  final Color textSecondary;
  final Color muted;
  final Color mutedDark;
  final Color icon;
  final Color danger;
  final Color success;
  final Color warning;
  final Color info;
  final Color mapAccent;
  final Color inputFill;
  final Color divider;
  final Color shadow;
  final Color glowGold;
  final Color glowBlue;
  final Color navyCardA;
  final Color navyCardB;
  final Color navyCardC;
  final Color cardText;
  final Color cardMuted;

  static const LuxuryPalette dark = LuxuryPalette(
    brightness: Brightness.dark,
    backgroundTop: Color(0xFF070D1A),
    backgroundMid: Color(0xFF0B1528),
    backgroundBottom: Color(0xFF060B16),
    surface: Color(0xFF101C33),
    surfaceHigh: Color(0xFF182742),
    cardGlass: Color(0xB3101B30),
    cardGlassStrong: Color(0xF20C172B),
    cardBorder: Color(0x1FFFFFFF),
    gold: Color(0xFFE6C17A),
    goldSoft: Color(0xFFF5E5C0),
    goldDeep: Color(0xFFB79352),
    onGold: Color(0xFF0B1322),
    textPrimary: Color(0xFFF6F8FC),
    textSecondary: Color(0xFFCBD5E6),
    muted: Color(0xFF93A1BA),
    mutedDark: Color(0xFF6B7690),
    icon: Color(0xFFA9B7D0),
    danger: Color(0xFFFF6B70),
    success: Color(0xFF41D39A),
    warning: Color(0xFFF0B36A),
    info: Color(0xFF7FA8F5),
    mapAccent: Color(0xFF9C7A32),
    inputFill: Color(0x14FFFFFF),
    divider: Color(0x14FFFFFF),
    shadow: Color(0x66000000),
    glowGold: Color(0x26E6C17A),
    glowBlue: Color(0x224A7BD0),
    navyCardA: Color(0xFF1A3259),
    navyCardB: Color(0xFF102243),
    navyCardC: Color(0xFF0B1830),
    cardText: Color(0xFFF6F8FC),
    cardMuted: Color(0x99FFFFFF),
  );

  static const LuxuryPalette light = LuxuryPalette(
    brightness: Brightness.light,
    backgroundTop: Color(0xFFEEF2F9),
    backgroundMid: Color(0xFFF8FAFD),
    backgroundBottom: Color(0xFFE8EEF7),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEAF0F8),
    cardGlass: Color(0xCCFFFFFF),
    cardGlassStrong: Color(0xF7FFFFFF),
    cardBorder: Color(0x140B1B36),
    gold: Color(0xFF9A7636),
    goldSoft: Color(0xFF7C5E25),
    goldDeep: Color(0xFF5E4719),
    onGold: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0C1628),
    textSecondary: Color(0xFF35435B),
    muted: Color(0xFF5E6C84),
    mutedDark: Color(0xFF7A869C),
    icon: Color(0xFF55657F),
    danger: Color(0xFFC93B40),
    success: Color(0xFF15855A),
    warning: Color(0xFF9A6212),
    info: Color(0xFF2C5FB8),
    mapAccent: Color(0xFF9C7A32),
    inputFill: Color(0x0F0B1B36),
    divider: Color(0x120B1B36),
    shadow: Color(0x1F0B1B36),
    glowGold: Color(0x24D9B36C),
    glowBlue: Color(0x1F7FA6E8),
    navyCardA: Color(0xFF1A3259),
    navyCardB: Color(0xFF102243),
    navyCardC: Color(0xFF0B1830),
    cardText: Color(0xFFF6F8FC),
    cardMuted: Color(0x99FFFFFF),
  );

  static LuxuryPalette _current = dark;

  static LuxuryPalette get current => _current;

  static void activate(Brightness brightness) {
    _current = brightness == Brightness.light ? light : dark;
  }

  static LuxuryPalette of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light ? light : dark;
}

/// Semantik rəng tokenləri. Aktiv tema palitrasından oxunur.
class LuxuryColors {
  static LuxuryPalette get _p => LuxuryPalette.current;

  static Color get background => _p.backgroundBottom;
  static Color get backgroundAlt => _p.surfaceHigh;
  static Color get surface => _p.surface;
  static Color get surfaceHigh => _p.surfaceHigh;
  static Color get card => _p.cardGlass;
  static Color get cardStrong => _p.cardGlassStrong;
  static Color get cardBorder => _p.cardBorder;
  static Color get cardSolid => _p.cardGlassStrong;
  static Color get primary => _p.gold;
  static Color get gold => _p.gold;
  static Color get goldSoft => _p.goldSoft;
  static Color get goldDeep => _p.goldDeep;
  static Color get onPrimary => _p.onGold;
  static Color get accent => _p.gold;
  static Color get textPrimary => _p.textPrimary;
  static Color get textSecondary => _p.textSecondary;
  static Color get muted => _p.muted;
  static Color get mutedDark => _p.mutedDark;
  static Color get icon => _p.icon;
  static Color get danger => _p.danger;
  static Color get success => _p.success;
  static Color get warning => _p.warning;
  static Color get info => _p.info;
  static Color get mapAccent => _p.mapAccent;
  static Color get inputFill => _p.inputFill;
  static Color get divider => _p.divider;
  static Color get shadow => _p.shadow;
  static Color get cardText => _p.cardText;
  static Color get cardMuted => _p.cardMuted;
}

/// Vahid dizayn sistemi: radiuslar.
class LuxuryRadii {
  static const xs = 10.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 26.0;
  static const pill = 999.0;
}

/// Vahid dizayn sistemi: boşluqlar (4/8 şəbəkəsi).
class LuxurySpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

/// Vahid dizayn sistemi: animasiya vaxtları və əyriləri.
class LuxuryMotion {
  static const fast = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 220);
  static const slow = Duration(milliseconds: 320);
  static const curve = Curves.easeOutCubic;
}

/// Qızılı vurğu gradienti (seçilmiş elementlər və loqo üçün).
LinearGradient get goldGradient => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        LuxuryColors.goldSoft,
        LuxuryColors.gold,
        LuxuryColors.goldDeep,
      ],
    );

/// Tünd navy kart gradienti (balans kartı, vəsiqə kartı, mağaza qapağı).
LinearGradient get navyCardGradient => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        LuxuryPalette.current.navyCardA,
        LuxuryPalette.current.navyCardB,
        LuxuryPalette.current.navyCardC,
      ],
    );

/// Arxa fon gradienti.
class LuxuryGradient {
  static LinearGradient get background => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          LuxuryPalette.current.backgroundTop,
          LuxuryPalette.current.backgroundMid,
          LuxuryPalette.current.backgroundBottom,
        ],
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
  );
}

/// Tətbiqin ümumi arxa fonu: yumşaq gradient + çox incə işıq ləkələri.
class LuxuryBackground extends StatelessWidget {
  const LuxuryBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [p.backgroundTop, p.backgroundMid, p.backgroundBottom],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            right: -140,
            child: IgnorePointer(
              child: Container(
                width: 360,
                height: 360,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [p.glowGold, p.glowGold.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -200,
            left: -160,
            child: IgnorePointer(
              child: Container(
                width: 400,
                height: 400,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [p.glowBlue, p.glowBlue.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

/// Rejimə uyğun premium tema (açıq və ya tünd).
ThemeData luxuryTheme(Brightness brightness) {
  final p = brightness == Brightness.light
      ? LuxuryPalette.light
      : LuxuryPalette.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.gold,
    onPrimary: p.onGold,
    primaryContainer: brightness == Brightness.dark
        ? const Color(0xFF1A2C4E)
        : const Color(0xFFF3E7CF),
    onPrimaryContainer:
        brightness == Brightness.dark ? p.goldSoft : const Color(0xFF4A3712),
    secondary: p.gold,
    onSecondary: p.onGold,
    secondaryContainer: brightness == Brightness.dark
        ? const Color(0xFF1B2D4F)
        : const Color(0xFFEFE4CF),
    onSecondaryContainer:
        brightness == Brightness.dark ? p.goldSoft : const Color(0xFF4A3712),
    tertiary: p.success,
    onTertiary: brightness == Brightness.dark
        ? const Color(0xFF052117)
        : Colors.white,
    error: p.danger,
    onError: brightness == Brightness.dark
        ? const Color(0xFF1A0507)
        : Colors.white,
    surface: p.surface,
    onSurface: p.textPrimary,
    onSurfaceVariant: p.muted,
    surfaceContainerHighest: p.surfaceHigh,
    surfaceTint: Colors.transparent,
    outline: p.cardBorder,
    outlineVariant: p.divider,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  final textTheme = TextTheme(
    displaySmall: TextStyle(
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.8,
      color: p.textPrimary,
    ),
    headlineMedium: TextStyle(
      fontSize: 27,
      height: 1.15,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
      color: p.textPrimary,
    ),
    headlineSmall: TextStyle(
      fontSize: 23,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: p.textPrimary,
    ),
    titleLarge: TextStyle(
      fontSize: 19,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: p.textPrimary,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: p.textPrimary,
    ),
    titleSmall: TextStyle(
      fontSize: 15,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: p.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: p.textSecondary,
    ),
    bodyMedium: TextStyle(
      fontSize: 14.5,
      height: 1.5,
      fontWeight: FontWeight.w400,
      color: p.textSecondary,
    ),
    bodySmall: TextStyle(
      fontSize: 13,
      height: 1.4,
      fontWeight: FontWeight.w400,
      color: p.muted,
    ),
    labelLarge: TextStyle(
      fontSize: 15,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: p.textPrimary,
    ),
    labelMedium: TextStyle(
      fontSize: 13,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: p.textSecondary,
    ),
    labelSmall: TextStyle(
      fontSize: 12,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: p.muted,
    ),
  );

  final radius16 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(LuxuryRadii.md),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: p.surface,
    textTheme: textTheme,
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.lg),
        side: BorderSide(color: p.cardBorder),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontFamily: 'Inter',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: p.textPrimary),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: BorderSide(color: p.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: BorderSide(color: p.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: BorderSide(color: p.gold, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: BorderSide(color: p.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: BorderSide(color: p.danger, width: 1.5),
      ),
      labelStyle: TextStyle(color: p.muted),
      floatingLabelStyle: TextStyle(color: p.gold),
      hintStyle: TextStyle(color: p.muted),
      prefixIconColor: p.icon,
      suffixIconColor: p.icon,
      errorStyle: TextStyle(color: p.danger),
      counterStyle: TextStyle(color: p.muted),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.gold,
        foregroundColor: p.onGold,
        disabledBackgroundColor: p.cardBorder,
        disabledForegroundColor: p.muted,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: radius16,
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        minimumSize: const Size(64, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        backgroundColor: p.inputFill,
        side: BorderSide(color: p.cardBorder),
        shape: radius16,
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.gold,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuxuryRadii.sm),
        ),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: p.gold,
        foregroundColor: p.onGold,
        elevation: 0,
        minimumSize: const Size(64, 50),
        shape: radius16,
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: p.icon,
        highlightColor: p.inputFill,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: p.gold,
      foregroundColor: p.onGold,
      elevation: 2,
      focusElevation: 2,
      hoverElevation: 3,
      highlightElevation: 3,
      shape: const CircleBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 48)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        side: WidgetStatePropertyAll(BorderSide(color: p.cardBorder)),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return p.gold;
          }
          return p.inputFill;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return p.onGold;
          }
          return p.textSecondary;
        }),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(
            fontFamily: 'Inter',
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.icon,
      textColor: p.textPrimary,
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontFamily: 'Inter',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: TextStyle(
        color: p.muted,
        fontFamily: 'Inter',
        fontSize: 13,
        height: 1.35,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.inputFill,
      selectedColor: p.gold.withValues(alpha: 0.18),
      checkmarkColor: p.gold,
      side: BorderSide(color: p.cardBorder),
      labelStyle: TextStyle(
        color: p.textSecondary,
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: TextStyle(
        color: p.goldSoft,
        fontFamily: 'Inter',
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(color: p.icon, size: 18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.pill),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      showCheckmark: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.xl),
        side: BorderSide(color: p.cardBorder),
      ),
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontFamily: 'Inter',
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: TextStyle(
        color: p.textSecondary,
        fontFamily: 'Inter',
        fontSize: 14.5,
        height: 1.5,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      modalBackgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: p.muted.withValues(alpha: 0.4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.dark
          ? const Color(0xFF1B2B46)
          : const Color(0xFF16243D),
      elevation: 6,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.sm),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.onGold;
        return brightness == Brightness.dark ? Colors.white : Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.gold;
        return p.muted.withValues(alpha: 0.3);
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.gold;
        return p.muted.withValues(alpha: 0.4);
      }),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: p.gold,
      inactiveTrackColor: p.muted.withValues(alpha: 0.25),
      thumbColor: p.gold,
      overlayColor: p.gold.withValues(alpha: 0.16),
      trackHeight: 4,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.gold,
      refreshBackgroundColor: Colors.transparent,
    ),
    dividerTheme: DividerThemeData(
      color: p.divider,
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.gold,
      selectionColor: p.gold.withValues(alpha: 0.3),
      selectionHandleColor: p.gold,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: brightness == Brightness.dark
            ? const Color(0xFF1B2A45)
            : const Color(0xFF16243D),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.cardBorder),
      ),
      textStyle: const TextStyle(
        color: Colors.white,
        fontFamily: 'Inter',
        fontSize: 12.5,
      ),
    ),
    dividerColor: p.divider,
  );
}

/// Köhnə çağırışlar üçün tünd tema.
ThemeData luxuryDarkTheme() => luxuryTheme(Brightness.dark);

/// Köhnə çağırışlar üçün açıq tema.
ThemeData luxuryLightTheme() => luxuryTheme(Brightness.light);

/// Şüşə konteyner widget-ı (blur + yarımşəffaf səth + incə border).
class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding,
    this.margin,
    this.fill,
    this.border,
    this.blur = 18,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? fill;
  final Color? border;
  final double blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    final shape = BorderRadius.circular(radius);
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: p.shadow,
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                color: fill ?? p.cardGlass,
                borderRadius: shape,
                border: Border.all(color: border ?? p.cardBorder),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Alt naviqasiya üçün üzən şüşə (glassmorphism) kapsula.
class GlassNavBar extends StatelessWidget {
  const GlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 68,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                color: p.cardGlassStrong,
                border: Border.all(color: p.cardBorder, width: 1),
                boxShadow: [
                  BoxShadow(
                    color: p.shadow,
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (var i = 0; i < destinations.length; i++)
                    Expanded(
                      child: _GlassNavItem(
                        destination: destinations[i],
                        selected: i == selectedIndex,
                        onTap: () => onDestinationSelected(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavItem extends StatelessWidget {
  const _GlassNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    final icon = selected
        ? (destination.selectedIcon ?? destination.icon)
        : destination.icon;

    return Semantics(
      selected: selected,
      button: true,
      label: destination.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(29),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: AnimatedContainer(
          duration: LuxuryMotion.base,
          curve: LuxuryMotion.curve,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(29),
            color: selected ? p.gold.withValues(alpha: 0.16) : Colors.transparent,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.max,
            children: [
              IconTheme(
                data: IconThemeData(
                  color: selected ? p.gold : p.icon,
                  size: 22,
                ),
                child: icon,
              ),
              const SizedBox(height: 3),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: selected ? p.gold : p.muted,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
