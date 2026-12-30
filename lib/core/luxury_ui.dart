import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'app_settings.dart';

/// Premium şüşə kart: blur, yarımşəffaf səth, incə border və toxunma effekti.
class LuxuryCard extends StatelessWidget {
  const LuxuryCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(LuxurySpacing.lg),
    this.margin,
    this.radius = LuxuryRadii.lg,
    this.onTap,
    this.fill,
    this.border,
    this.blur = 16,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? fill;
  final Color? border;
  final double blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    final shape = BorderRadius.circular(radius);
    final content = Padding(padding: padding, child: child);

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: shadow
              ? [
                  BoxShadow(
                    color: p.shadow,
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: shape,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Material(
              color: fill ?? p.cardGlass,
              shape: RoundedRectangleBorder(
                borderRadius: shape,
                side: BorderSide(color: border ?? p.cardBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: onTap == null
                  ? content
                  : InkWell(
                      onTap: onTap,
                      splashColor: p.gold.withValues(alpha: 0.12),
                      highlightColor: p.gold.withValues(alpha: 0.06),
                      child: content,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bölmə başlığı.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(4, 20, 4, 10),
  });

  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: p.muted,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                  ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Rəngli yumşaq "pill" nişanı (status, kateqoriya).
class PillBadge extends StatelessWidget {
  const PillBadge({
    super.key,
    required this.label,
    this.color,
    this.icon,
  });

  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = color ?? LuxuryColors.gold;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(LuxuryRadii.pill),
        border: Border.all(color: c.withValues(alpha: 0.24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: c),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: c,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

/// Yumşaq fonlu ikon qabı (vurğulu elementlər üçün).
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.color,
    this.size = 44,
  });

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? LuxuryColors.gold;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, color: c, size: size * 0.5),
    );
  }
}

/// Siyahı sətri: sadə ikon, başlıq, izah və sağ element.
class LuxuryRow extends StatelessWidget {
  const LuxuryRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor,
    this.titleColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? titleColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    final theme = Theme.of(context);
    final content = Padding(
      padding: padding,
      child: Row(
        children: [
          Icon(icon, color: iconColor ?? p.icon, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: titleColor,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 10),
            trailing!,
          ] else if (onTap != null)
            Icon(
              Icons.chevron_right,
              color: p.muted,
              size: 20,
            ),
        ],
      ),
    );

    return Material(
      color: Colors.transparent,
      child: onTap == null
          ? content
          : InkWell(
              onTap: onTap,
              splashColor: p.gold.withValues(alpha: 0.12),
              highlightColor: p.gold.withValues(alpha: 0.06),
              child: content,
            ),
    );
  }
}

/// Boş vəziyyət üçün səliqəli mərkəzi blok.
class LuxuryEmptyState extends StatelessWidget {
  const LuxuryEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon: icon, size: 64),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 16),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Tünd navy "bank kartı" səthi — balans və vəsiqə kartları üçün.
class NavyCardSurface extends StatelessWidget {
  const NavyCardSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = LuxuryRadii.xl,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = LuxuryPalette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [p.navyCardA, p.navyCardB, p.navyCardC],
        ),
        border: Border.all(color: p.gold.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Çip (EMV) görünüşü — bank kartı üzərində qızılı detal.
class CardChip extends StatelessWidget {
  const CardChip({super.key, this.width = 44, this.height = 33});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF5E5C0),
            Color(0xFFE6C17A),
            Color(0xFFB79352),
          ],
        ),
      ),
    );
  }
}
