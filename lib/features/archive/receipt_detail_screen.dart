import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
import '../../models/guide_transaction.dart';
import 'receipt_pdf.dart';

/// Çekə toxunduqda açılan ətraflı məlumat ekranı.
class ReceiptDetailScreen extends StatelessWidget {
  const ReceiptDetailScreen({super.key, required this.transaction});

  final GuideTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = transaction;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('receipt.title')),
        actions: [
          IconButton(
            tooltip: context.tr('receipts.pdf'),
            onPressed: () => _exportPdf(context),
            icon: const Icon(Icons.picture_as_pdf_outlined),
          ),
        ],
      ),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _header(context, scheme),
            const SizedBox(height: 14),
            GlassCard(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Column(
                children: [
                  _infoRow(
                    context,
                    Icons.storefront_outlined,
                    'receipt.store',
                    t.businessName,
                  ),
                  _infoRow(
                    context,
                    Icons.confirmation_number_outlined,
                    'receipt.number',
                    t.id.toUpperCase(),
                  ),
                  _infoRow(
                    context,
                    Icons.schedule,
                    'receipt.date',
                    formatDateTime(t.createdAt),
                  ),
                  if (t.touristName.isNotEmpty)
                    _infoRow(
                      context,
                      Icons.person_outline,
                      'receipt.tourist',
                      t.touristName,
                    ),
                  if (t.cardLast8.isNotEmpty)
                    _infoRow(
                      context,
                      Icons.credit_card,
                      'receipt.card',
                      t.maskedCard,
                    ),
                  _infoRow(
                    context,
                    Icons.flag_outlined,
                    'receipt.status',
                    context.tr(t.statusKey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _itemsCard(context, scheme, t),
            const SizedBox(height: 14),
            _totalsCard(context, scheme, t),
          ],
        ),
      ),
    );
  }

  Future<void> _exportPdf(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final language = context.appLanguage;
    final failedText = context.tr('receipts.pdfFailed', {'error': ''});
    try {
      await ReceiptPdf.share(
        receipts: [transaction],
        language: language,
        filename: 'macavela-cek-${transaction.id}.pdf',
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('$failedText$e')),
      );
    }
  }

  Widget _header(BuildContext context, ColorScheme scheme) {
    final t = transaction;
    final color = statusColor(context, t.status);
    return BrandGradientSurface(
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t.businessName,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: Text(
                  context.tr(t.statusKey),
                  style: TextStyle(
                    color: Color.lerp(Colors.white, color, 0.45),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            context.tr('receipt.total'),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t.grossAmount.toString(),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            formatDateTime(t.createdAt),
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.62),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(
    BuildContext context,
    IconData icon,
    String labelKey,
    String value,
  ) {
    final p = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIconBadge(
            icon: icon,
            color: Theme.of(context).colorScheme.primary,
            size: 36,
            iconSize: 17,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr(labelKey),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: p.textMuted,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _itemsCard(
    BuildContext context,
    ColorScheme scheme,
    GuideTransaction t,
  ) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIconBadge(
                icon: Icons.shopping_bag_outlined,
                color: scheme.primary,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Text(
                context.tr('receipt.items'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (t.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(context.tr('receipt.noItems')),
            )
          else
            for (final item in t.items) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${context.tr('receipt.qty', {
                                  'qty': '${item.quantity}'
                                })}'
                            ' × ${item.unitPrice}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      item.total.toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
        ],
      ),
    );
  }

  Widget _totalsCard(
    BuildContext context,
    ColorScheme scheme,
    GuideTransaction t,
  ) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (t.items.isNotEmpty)
            _totalRow(
              context,
              'receipt.subtotal',
              t.itemsTotal.toString(),
            ),
          _totalRow(
            context,
            'receipt.total',
            t.grossAmount.toString(),
            strong: true,
          ),
          const Divider(height: 22),
          _totalRow(
            context,
            'receipt.earning',
            t.commission?.toString() ?? '—',
            strong: true,
            color: scheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    BuildContext context,
    String labelKey,
    String value, {
    bool strong = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.tr(labelKey),
              style: TextStyle(
                fontWeight: strong ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
