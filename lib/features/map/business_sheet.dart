import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';
import '../../models/business.dart';
import '../../models/product.dart';

/// Mağaza kartı: yuxarıda komissiya və məlumat, altında ən çox satan məhsullar.
class BusinessSheet extends StatelessWidget {
  const BusinessSheet({
    super.key,
    required this.business,
    required this.scrollController,
    required this.onRoute,
  });

  final Business business;
  final ScrollController scrollController;

  /// true -> piyada, false -> maşınla.
  final void Function(bool walking) onRoute;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = AppPalette.of(context);
    final products = <Product>[...business.products]
      ..sort((a, b) => b.salesCount.compareTo(a.salesCount));

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.xl),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.glassStrong,
            border: Border(
              top: BorderSide(color: p.glassBorder),
            ),
          ),
          child: ListView(
            controller: scrollController,
            padding: EdgeInsets.zero,
            children: <Widget>[
              _cover(context, scheme),
              const AppSheetHandle(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      business.name,
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        if (business.category.isNotEmpty)
                          StatusPill(
                            label: business.category,
                            color: scheme.primary,
                            icon: Icons.category_outlined,
                          ),
                        if (business.commissionText.isNotEmpty)
                          StatusPill(
                            label: business.commissionText,
                            color: p.gold,
                            icon: Icons.percent_rounded,
                          ),
                      ],
                    ),
                    if (business.address.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Icon(
                            Icons.place_outlined,
                            size: 18,
                            color: p.textMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              business.address,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    _commissionBox(context, scheme),
                    if (business.description.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 14),
                      Text(
                        business.description,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => onRoute(true),
                            icon: const Icon(Icons.directions_walk),
                            label: Text(context.tr('sheet.walkingRoute')),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => onRoute(false),
                            icon: const Icon(Icons.directions_car),
                            label: Text(context.tr('sheet.driving')),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Row(
                      children: <Widget>[
                        AppIconBadge(
                          icon: Icons.local_fire_department_rounded,
                          color: p.gold,
                          size: 36,
                          iconSize: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr('sheet.popular'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (products.isEmpty)
                      GlassCard(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          context.tr('sheet.noProducts'),
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    else
                      GlassCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Column(
                          children: <Widget>[
                            for (var i = 0;
                                i < products.length;
                                i++) ...<Widget>[
                              if (i > 0) const Divider(height: 1),
                              _productTile(context, scheme, products[i]),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cover(BuildContext context, ColorScheme scheme) {
    final fallback = Container(
      height: 160,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[Color(0xFF0B1F3A), Color(0xFF24507A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.20),
            ),
          ),
          child: const Icon(
            Icons.storefront_rounded,
            size: 40,
            color: Colors.white,
          ),
        ),
      ),
    );

    final Widget image = business.imageUrl.isEmpty
        ? fallback
        : Image.network(
            business.imageUrl,
            height: 156,
            width: double.infinity,
            fit: BoxFit.cover,
            headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
            errorBuilder: (context, error, stack) => fallback,
          );

    return Stack(
      children: <Widget>[
        Image.network(
          business.imageUrl,
          height: 160,
          width: double.infinity,
          fit: BoxFit.cover,
          headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
          errorBuilder: (context, error, stack) => fallback,
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: <Color>[
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.35),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _commissionBox(BuildContext context, ColorScheme scheme) {
    final p = AppPalette.of(context);
    return BrandGradientSurface(
      radius: AppRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      colors: const <Color>[Color(0xFF0B1F3A), Color(0xFF1C3A5E)],
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.gold.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: p.gold.withValues(alpha: 0.35)),
            ),
            child: Icon(Icons.percent_rounded, color: p.gold, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr('sheet.commission'),
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
            ),
          ),
          Text(
            business.commissionText.isEmpty ? '—' : business.commissionText,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
          ),
        ],
      ),
    );
  }

  Widget _productTile(
      BuildContext context, ColorScheme scheme, Product product) {
    final theme = Theme.of(context);
    final p = AppPalette.of(context);
    final image = product.imageUrl.isEmpty
        ? Container(
            width: 58,
            height: 58,
            color: scheme.surfaceContainerHighest,
            child: Icon(
              Icons.fastfood_outlined,
              color: p.textMuted,
            ),
          )
        : Image.network(
            product.imageUrl,
            width: 58,
            height: 58,
            fit: BoxFit.cover,
            headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
            errorBuilder: (context, error, stack) => Container(
              width: 58,
              height: 58,
              color: scheme.surfaceContainerHighest,
              child: Icon(
                Icons.image_not_supported_outlined,
                color: p.textMuted,
              ),
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          ClipRRect(borderRadius: BorderRadius.circular(14), child: image),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  product.salesCount > 0
                      ? context.tr(
                          'sheet.sales',
                          {'count': '${product.salesCount}'},
                        )
                      : context.tr('sheet.newProduct'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            product.price.toString(),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: scheme.primary,
                ),
          ),
        ],
      ),
    );
  }
}
