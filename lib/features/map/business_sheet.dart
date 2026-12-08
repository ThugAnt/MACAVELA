import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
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
    final products = <Product>[...business.products]
      ..sort((a, b) => b.salesCount.compareTo(a.salesCount));

    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: ListView(
        controller: scrollController,
        padding: EdgeInsets.zero,
        children: [
          _cover(scheme),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  business.name,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                if (business.category.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        label: Text(business.category),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                if (business.address.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.place_outlined,
                        size: 18,
                        color: scheme.onSurfaceVariant,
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
                const SizedBox(height: 14),
                _commissionBox(context, scheme),
                if (business.description.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    business.description,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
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
                const SizedBox(height: 24),
                Row(
                  children: [
                    Icon(Icons.local_fire_department, color: scheme.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        context.tr('sheet.popular'),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (products.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      context.tr('sheet.noProducts'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                else
                  for (final product in products)
                    _productTile(context, scheme, product),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _cover(ColorScheme scheme) {
    final fallback = Container(
      height: 150,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(Icons.storefront, size: 56, color: Colors.white.withValues(alpha: 0.9)),
    );

    if (business.imageUrl.isEmpty) return fallback;

    return Image.network(
      business.imageUrl,
      height: 150,
      width: double.infinity,
      fit: BoxFit.cover,
      headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
      errorBuilder: (context, error, stack) => fallback,
    );
  }

  Widget _commissionBox(BuildContext context, ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.percent, color: scheme.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              context.tr('sheet.commission'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(color: scheme.onPrimaryContainer),
            ),
          ),
          Text(
            business.commissionText.isEmpty ? '—' : business.commissionText,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                ),
          ),
        ],
      ),
    );
  }

  Widget _productTile(BuildContext context, ColorScheme scheme, Product product) {
    final image = product.imageUrl.isEmpty
        ? Container(
            width: 64,
            height: 64,
            color: scheme.surfaceContainerHighest,
            child: Icon(Icons.fastfood_outlined, color: scheme.onSurfaceVariant),
          )
        : Image.network(
            product.imageUrl,
            width: 64,
            height: 64,
            fit: BoxFit.cover,
            headers: const {'User-Agent': 'MACAVELA/0.1 (Flutter)'},
            errorBuilder: (context, error, stack) => Container(
              width: 64,
              height: 64,
              color: scheme.surfaceContainerHighest,
              child: Icon(Icons.image_not_supported_outlined,
                  color: scheme.onSurfaceVariant),
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: image),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  product.salesCount > 0
                      ? context.tr('sheet.sales', {'count': '${product.salesCount}'})
                      : context.tr('sheet.newProduct'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            product.price.toString(),
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.bold, color: scheme.primary),
          ),
        ],
      ),
    );
  }
}
