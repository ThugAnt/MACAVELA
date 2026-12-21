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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final products = <Product>[...business.products]
      ..sort((a, b) => b.salesCount.compareTo(a.salesCount));

    return Material(
      color: const Color(0xFF0E1A30),
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: ListView(
        controller: scrollController,
        padding: EdgeInsets.zero,
        children: [
          _cover(context),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        business.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (business.category.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      PillBadge(
                        label: business.category,
                        color: LuxuryColors.goldSoft,
                      ),
                    ],
                  ],
                ),
                if (business.address.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 18,
                        color: LuxuryColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          business.address,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: LuxuryColors.muted),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                _commissionBox(context),
                if (business.description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    business.description,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => onRoute(true),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                        ),
                        icon: const Icon(Icons.directions_walk),
                        label: Text(
                          context.tr('sheet.walkingRoute'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => onRoute(false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: const Color(0x0DFFFFFF),
                        ),
                        icon: const Icon(Icons.directions_car),
                        label: Text(
                          context.tr('sheet.driving'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department_outlined,
                      color: LuxuryColors.gold,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('sheet.popular'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      context.tr('sheet.noProducts'),
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                else
                  LuxuryCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < products.length; i++) ...[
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
    );
  }

  Widget _cover(BuildContext context) {
    final fallback = Container(
      height: 156,
      width: double.infinity,
      decoration: const BoxDecoration(gradient: navyCardGradient),
      child: Center(
        child: Icon(
          Icons.storefront,
          size: 52,
          color: LuxuryColors.gold.withValues(alpha: 0.8),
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
      children: [
        image,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 56,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF0E1A30).withValues(alpha: 0),
                    const Color(0xFF0E1A30),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _commissionBox(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LuxuryRadii.lg),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            LuxuryColors.gold.withValues(alpha: 0.16),
            LuxuryColors.gold.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(color: LuxuryColors.gold.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          const IconBadge(
            icon: Icons.percent,
            color: LuxuryColors.gold,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr('sheet.commission'),
              style: theme.textTheme.titleSmall?.copyWith(
                color: LuxuryColors.goldSoft,
              ),
            ),
          ),
          Text(
            business.commissionText.isEmpty ? '—' : business.commissionText,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: LuxuryColors.gold,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _productTile(BuildContext context, ColorScheme scheme, Product product) {
    final theme = Theme.of(context);
    final placeholder = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      color: LuxuryColors.surfaceHigh,
      child: const Icon(
        Icons.fastfood_outlined,
        color: LuxuryColors.muted,
        size: 22,
      ),
    );
    final image = product.imageUrl.isEmpty
        ? placeholder
        : Image.network(
            product.imageUrl,
            width: 52,
            height: 52,
            fit: BoxFit.cover,
            headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
            errorBuilder: (context, error, stack) => Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              color: LuxuryColors.surfaceHigh,
              child: const Icon(
                Icons.image_not_supported_outlined,
                color: LuxuryColors.muted,
                size: 22,
              ),
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: image),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  product.salesCount > 0
                      ? context
                          .tr('sheet.sales', {'count': '${product.salesCount}'})
                      : context.tr('sheet.newProduct'),
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            product.price.toString(),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: LuxuryColors.goldSoft,
            ),
          ),
        ],
      ),
    );
  }
}
