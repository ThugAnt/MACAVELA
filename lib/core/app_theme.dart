import 'dart:ui';

import 'package:flutter/material.dart';

/// Vahid dizayn sistemi: rənglər.
class LuxuryColors {
  static const background = Color(0xFF070A0F);
  static const backgroundAlt = Color(0xFF0D1A33);
  static const surface = Color(0xFF111827);
  static const surfaceHigh = Color(0xFF182134);
  static const card = Color(0x14FFFFFF); // ~8% ağ
  static const cardBorder = Color(0x1FFFFFFF); // ~12% ağ
  static const cardSolid = Color(0xF2111A2C);
  static const primary = Colors.white;
  static const onPrimary = Color(0xFF070A0F);
  static const accent = Color(0xFF4764A5);
  static const turquoise = Color(0xFF2EE6D6);
  static const textPrimary = Color(0xFFF4F6FB);
  static const textSecondary = Color(0xFFE6EAF5);
  static const muted = Color(0xFF9DA4BC);
  static const mutedDark = Color(0xFF6E7893);
  static const danger = Color(0xFFFF5C63);
  static const success = Color(0xFF3DDC97);
  static const mapAccent = Color(0xFF0B8F86);
}

/// Vahid dizayn sistemi: radiuslar.
class LuxuryRadii {
  static const sm = 14.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const xl = 28.0;
  static const pill = 999.0;
}

/// Vahid dizayn sistemi: boşluqlar.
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

/// Arxa fon gradienti.
class LuxuryGradient {
  static const background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF06090E),
      Color(0xFF0D1A33),
      Color(0xFF070C14),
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
    boxShadow: const [
      BoxShadow(
        color: Color(0x33000000),
        blurRadius: 24,
        offset: Offset(0, 12),
      ),
    ],
  );
}

/// Tətbiqin ümumi arxa fonu: tünd gradient + yüngül firuzəyi işıq.
class LuxuryBackground extends StatelessWidget {
  const LuxuryBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: LuxuryGradient.background),
      child: Stack(
        children: [
          Positioned(
            top: -160,
            right: -120,
            child: IgnorePointer(
              child: Container(
                width: 360,
                height: 360,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0x242EE6D6), Color(0x002EE6D6)],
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

/// Premium dark tema.
ThemeData luxuryDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: LuxuryColors.accent,
    brightness: Brightness.dark,
  ).copyWith(
    primary: LuxuryColors.primary,
    onPrimary: LuxuryColors.onPrimary,
    primaryContainer: const Color(0xFF1A2A4A),
    onPrimaryContainer: const Color(0xFFDCE7FF),
    secondary: LuxuryColors.accent,
    onSecondary: Colors.white,
    secondaryContainer: const Color(0xFF1B2B4D),
    onSecondaryContainer: const Color(0xFFDCE7FF),
    surface: LuxuryColors.surface,
    onSurface: LuxuryColors.textPrimary,
    onSurfaceVariant: LuxuryColors.muted,
    surfaceContainerHighest: LuxuryColors.surfaceHigh,
    error: LuxuryColors.danger,
    onError: Colors.white,
    outline: const Color(0x3DFFFFFF),
    outlineVariant: const Color(0x1FFFFFFF),
  );

  const textTheme = TextTheme(
    displaySmall: TextStyle(
      fontSize: 34,
      height: 1.1,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.8,
      color: LuxuryColors.textPrimary,
    ),
    headlineMedium: TextStyle(
      fontSize: 28,
      height: 1.15,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: LuxuryColors.textPrimary,
    ),
    headlineSmall: TextStyle(
      fontSize: 22,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
      color: LuxuryColors.textPrimary,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 1.25,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
      color: LuxuryColors.textPrimary,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: LuxuryColors.textPrimary,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: LuxuryColors.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 1.45,
      color: LuxuryColors.textSecondary,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      height: 1.45,
      color: LuxuryColors.textSecondary,
    ),
    bodySmall: TextStyle(
      fontSize: 12.5,
      height: 1.4,
      color: LuxuryColors.muted,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
      color: Colors.white,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.2,
      color: Color(0xFFC7CEE0),
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: LuxuryColors.muted,
    ),
  );

  final radius16 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(16),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: textTheme,
    cardTheme: CardThemeData(
      color: LuxuryColors.card,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 4),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.lg),
        side: const BorderSide(color: LuxuryColors.cardBorder),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      iconTheme: IconThemeData(color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0x0FFFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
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
        borderSide: const BorderSide(color: Color(0x992EE6D6), width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LuxuryColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: LuxuryColors.danger, width: 1.4),
      ),
      labelStyle: const TextStyle(color: LuxuryColors.muted),
      floatingLabelStyle: const TextStyle(color: Color(0xFFB9C2DA)),
      hintStyle: const TextStyle(color: LuxuryColors.muted),
      prefixIconColor: const Color(0xFFB9C2DA),
      suffixIconColor: const Color(0xFFB9C2DA),
      errorStyle: const TextStyle(color: LuxuryColors.danger),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: radius16,
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: const BorderSide(color: Color(0x33FFFFFF)),
        shape: radius16,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuxuryRadii.sm),
        ),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: LuxuryColors.onPrimary,
        elevation: 0,
        minimumSize: const Size(64, 50),
        shape: radius16,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: const Color(0xFFDDE3F5),
        highlightColor: const Color(0x1AFFFFFF),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Colors.white,
      foregroundColor: LuxuryColors.onPrimary,
      elevation: 4,
      focusElevation: 4,
      hoverElevation: 6,
      highlightElevation: 6,
      shape: CircleBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0x24FFFFFF)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return const Color(0x0AFFFFFF);
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return LuxuryColors.onPrimary;
          }
          return const Color(0xFFDDE3F5);
        }),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: Color(0xFFB9C2DA),
      textColor: LuxuryColors.textPrimary,
      titleTextStyle: TextStyle(
        color: LuxuryColors.textPrimary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: TextStyle(
        color: LuxuryColors.muted,
        fontSize: 12.5,
        height: 1.35,
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: const Color(0x12FFFFFF),
      selectedColor: const Color(0x332EE6D6),
      side: const BorderSide(color: LuxuryColors.cardBorder),
      labelStyle: const TextStyle(
        color: LuxuryColors.textPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: const TextStyle(
        color: LuxuryColors.onPrimary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.pill),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF101828),
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.lg),
        side: const BorderSide(color: Color(0x24FFFFFF)),
      ),
      titleTextStyle: const TextStyle(
        color: LuxuryColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: LuxuryColors.textSecondary,
        fontSize: 14,
        height: 1.45,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: LuxuryColors.surface,
      modalBackgroundColor: LuxuryColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF182134),
      elevation: 6,
      contentTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.sm),
        side: const BorderSide(color: Color(0x24FFFFFF)),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const Color(0xFF06110F);
        }
        return Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return LuxuryColors.turquoise;
        }
        return const Color(0x26FFFFFF);
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return LuxuryColors.turquoise;
        }
        return const Color(0x33FFFFFF);
      }),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: LuxuryColors.turquoise,
      inactiveTrackColor: Color(0x24FFFFFF),
      thumbColor: Colors.white,
      overlayColor: Color(0x292EE6D6),
      trackHeight: 4,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 18),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: LuxuryColors.turquoise,
      refreshBackgroundColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0x14FFFFFF),
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: LuxuryColors.turquoise,
      selectionColor: Color(0x4D2EE6D6),
      selectionHandleColor: LuxuryColors.turquoise,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF1B2438),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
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

/// Alt naviqasiya üçün üzən şüşə (glassmorphism) kapsula.
/// Ekranın kənarlarından boşluqla ayrılır və sistem naviqasiyasından yuxarıda durur.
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
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xC20E1A2C), // tünd göy, yarımşəffaf
                    Color(0xDB050A12),
                  ],
                ),
                border: Border.all(color: const Color(0x2EFFFFFF), width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 28,
                    offset: Offset(0, 12),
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
    final icon = selected
        ? (destination.selectedIcon ?? destination.icon)
        : destination.icon;
    final color = selected ? Colors.white : const Color(0xB3FFFFFF);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: AnimatedContainer(
        duration: LuxuryMotion.base,
        curve: LuxuryMotion.curve,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x382EE6D6), Color(0x0D2EE6D6)],
                )
              : null,
          border: Border.all(
            color: selected ? const Color(0x45FFFFFF) : Colors.transparent,
            width: 1,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x522EE6D6),
                    blurRadius: 18,
                    spreadRadius: 0,
                  ),
                ]
              : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: [
            IconTheme(
              data: IconThemeData(
                color: selected ? Colors.white : const Color(0xCCFFFFFF),
                size: 22,
              ),
              child: icon,
            ),
            const SizedBox(height: 2),
            Text(
              destination.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
