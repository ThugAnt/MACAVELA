import 'dart:ui';

import 'package:flutter/material.dart';

/// Vahid dizayn sistemi: rənglər (tünd navy + gold).
class LuxuryColors {
  static const background = Color(0xFF050A15);
  static const backgroundAlt = Color(0xFF0C1B36);
  static const surface = Color(0xFF0E1A2F);
  static const surfaceHigh = Color(0xFF15243E);
  static const card = Color(0x12FFFFFF); // ~7% ağ
  static const cardBorder = Color(0x1FFFFFFF); // ~12% ağ
  static const cardSolid = Color(0xF20E1A30);
  static const primary = Color(0xFFE3BD6F); // gold
  static const gold = Color(0xFFE3BD6F);
  static const goldSoft = Color(0xFFF3E2B8);
  static const goldDeep = Color(0xFFB18A43);
  static const onPrimary = Color(0xFF081120);
  static const accent = Color(0xFFE3BD6F);
  static const textPrimary = Color(0xFFF5F7FC);
  static const textSecondary = Color(0xFFE2E7F2);
  static const muted = Color(0xFFA3ACC4);
  static const mutedDark = Color(0xFF6F7A95);
  static const danger = Color(0xFFFF6B70);
  static const success = Color(0xFF3DDC97);
  static const warning = Color(0xFFF0B36A);
  static const info = Color(0xFF7FA8F5);
  static const mapAccent = Color(0xFF9C7A32);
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

/// Qızılı vurğu gradienti (seçilmiş elementlər üçün).
const LinearGradient goldGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [LuxuryColors.goldSoft, LuxuryColors.gold, LuxuryColors.goldDeep],
);

/// Tünd navy kart gradienti (balans kartı, vəsiqə kartı).
const LinearGradient navyCardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF14294B), Color(0xFF0B1C38), Color(0xFF081428)],
);

/// Arxa fon gradienti.
class LuxuryGradient {
  static const background = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF03070F),
      Color(0xFF0A1830),
      Color(0xFF040912),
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

/// Tətbiqin ümumi arxa fonu: tünd navy gradient + yüngül qızılı işıq.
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
            top: -180,
            right: -140,
            child: IgnorePointer(
              child: Container(
                width: 380,
                height: 380,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0x22E3BD6F), Color(0x00E3BD6F)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -220,
            left: -160,
            child: IgnorePointer(
              child: Container(
                width: 420,
                height: 420,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0x1F4A7BD0), Color(0x004A7BD0)],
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

/// Premium dark tema (navy + gold).
ThemeData luxuryDarkTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0B1F3A),
    brightness: Brightness.dark,
  ).copyWith(
    primary: LuxuryColors.gold,
    onPrimary: LuxuryColors.onPrimary,
    primaryContainer: const Color(0xFF1A2C4E),
    onPrimaryContainer: const Color(0xFFF3E2B8),
    secondary: LuxuryColors.gold,
    onSecondary: LuxuryColors.onPrimary,
    secondaryContainer: const Color(0xFF1B2D4F),
    onSecondaryContainer: const Color(0xFFF3E2B8),
    tertiary: LuxuryColors.success,
    surface: LuxuryColors.surface,
    onSurface: LuxuryColors.textPrimary,
    onSurfaceVariant: LuxuryColors.muted,
    surfaceContainerHighest: LuxuryColors.surfaceHigh,
    error: LuxuryColors.danger,
    onError: const Color(0xFF1A0507),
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
      fontSize: 14.5,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: LuxuryColors.textPrimary,
    ),
    bodyLarge: TextStyle(
      fontSize: 15.5,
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
      fontWeight: FontWeight.w700,
      letterSpacing: 0.1,
      color: Colors.white,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 1.2,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: Color(0xFFB9C2DA),
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 1.3,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      color: LuxuryColors.muted,
    ),
  );

  final radius16 = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(LuxuryRadii.md),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: textTheme,
    cardTheme: CardThemeData(
      color: LuxuryColors.surface,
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
      titleSpacing: 20,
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
      fillColor: const Color(0x0DFFFFFF),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: const BorderSide(color: LuxuryColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: const BorderSide(color: LuxuryColors.cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: const BorderSide(color: LuxuryColors.gold, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: const BorderSide(color: LuxuryColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.md),
        borderSide: const BorderSide(color: LuxuryColors.danger, width: 1.4),
      ),
      labelStyle: const TextStyle(color: LuxuryColors.muted),
      floatingLabelStyle: const TextStyle(color: LuxuryColors.goldSoft),
      hintStyle: const TextStyle(color: LuxuryColors.muted),
      prefixIconColor: const Color(0xFFB9C2DA),
      suffixIconColor: const Color(0xFFB9C2DA),
      errorStyle: const TextStyle(color: LuxuryColors.danger),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: LuxuryColors.gold,
        foregroundColor: LuxuryColors.onPrimary,
        disabledBackgroundColor: const Color(0x24FFFFFF),
        disabledForegroundColor: const Color(0x80FFFFFF),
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
        foregroundColor: LuxuryColors.textPrimary,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: const BorderSide(color: Color(0x33FFFFFF)),
        shape: radius16,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: LuxuryColors.gold,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LuxuryRadii.sm),
        ),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: LuxuryColors.gold,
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
      backgroundColor: LuxuryColors.gold,
      foregroundColor: LuxuryColors.onPrimary,
      elevation: 3,
      focusElevation: 3,
      hoverElevation: 4,
      highlightElevation: 4,
      shape: CircleBorder(),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(64, 44)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 14),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: Color(0x24FFFFFF)),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return LuxuryColors.gold;
          }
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
      backgroundColor: const Color(0x0FFFFFFF),
      selectedColor: const Color(0x33E3BD6F),
      checkmarkColor: LuxuryColors.goldSoft,
      side: const BorderSide(color: LuxuryColors.cardBorder),
      labelStyle: const TextStyle(
        color: LuxuryColors.textSecondary,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: const TextStyle(
        color: LuxuryColors.goldSoft,
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.pill),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      showCheckmark: false,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: const Color(0xFF101D35),
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LuxuryRadii.xl),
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
      backgroundColor: Color(0xFF0E1A30),
      modalBackgroundColor: Color(0xFF0E1A30),
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Color(0x33FFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF17263F),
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
          return LuxuryColors.onPrimary;
        }
        return Colors.white;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return LuxuryColors.gold;
        }
        return const Color(0x26FFFFFF);
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return LuxuryColors.gold;
        }
        return const Color(0x33FFFFFF);
      }),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: LuxuryColors.gold,
      inactiveTrackColor: Color(0x24FFFFFF),
      thumbColor: LuxuryColors.goldSoft,
      overlayColor: Color(0x29E3BD6F),
      trackHeight: 4,
      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 8),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 18),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: LuxuryColors.gold,
      refreshBackgroundColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0x1AFFFFFF),
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: LuxuryColors.gold,
      selectionColor: Color(0x4DE3BD6F),
      selectionHandleColor: LuxuryColors.gold,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: const Color(0xFF1B2A45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x24FFFFFF)),
      ),
      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: LuxuryColors.card,
      indicatorColor: LuxuryColors.gold,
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
    this.fill,
    this.border,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? fill;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: glassDecoration(radius: radius, fill: fill, border: border),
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
                    Color(0xD9122140), // tünd navy, yarımşəffaf
                    Color(0xE6050B17),
                  ],
                ),
                border: Border.all(color: const Color(0x2BFFFFFF), width: 1),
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
    final color = selected ? LuxuryColors.goldSoft : const Color(0xB3FFFFFF);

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
                  colors: [Color(0x33E3BD6F), Color(0x0DE3BD6F)],
                )
              : null,
          border: Border.all(
            color: selected ? const Color(0x3DE3BD6F) : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.max,
          children: [
            IconTheme(
              data: IconThemeData(
                color: selected ? LuxuryColors.gold : const Color(0xCCFFFFFF),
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
                fontSize: 10.5,
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
