import 'dart:ui';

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
  static const turquoise = Color(0xFF2EE6D6);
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
                    Color(0xB30E2036), // tünd göy, yarı şəffaf
                    Color(0xD9071220),
                  ],
                ),
                border: Border.all(color: const Color(0x33FFFFFF), width: 1),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 10),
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
    final icon =
        selected ? (destination.selectedIcon ?? destination.icon) : destination.icon;
    final color = selected ? Colors.white : const Color(0xB3FFFFFF);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x332EE6D6), Color(0x0D2EE6D6)],
                )
              : null,
          border: Border.all(
            color: selected ? const Color(0x40FFFFFF) : Colors.transparent,
            width: 1,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x4D2EE6D6),
                    blurRadius: 16,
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
