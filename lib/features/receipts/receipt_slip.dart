import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../models/sb_models.dart';

/// Çekin görünüşü: fiskal çek kimi çərçivə, məlumatlar və çekin şəkli.
/// Həm bələdçi, həm mağaza sahibi tərəfində eyni görünür.
class ReceiptSlip extends StatelessWidget {
  const ReceiptSlip({
    super.key,
    required this.businessName,
    required this.fiscalId,
    required this.amount,
    this.guideName = '',
    this.guidePhone = '',
    this.createdAt,
    this.imageUrl = '',
    this.statusLabel = '',
    this.statusColor,
    this.note = '',
    this.footer,
    this.compactImage = false,
  });

  final String businessName;
  final String fiscalId;
  final double amount;
  final String guideName;
  final String guidePhone;
  final DateTime? createdAt;
  final String imageUrl;
  final String statusLabel;
  final Color? statusColor;
  final String note;

  /// Çekin altında göstərilən düymələr.
  final Widget? footer;

  /// Siyahıda kiçik şəkil göstərmək üçün.
  final bool compactImage;

  void _openImage(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(8),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    context.tr('image.loadFailed'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton(
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final border = scheme.outlineVariant;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  businessName.isEmpty
                      ? context.tr('receipt.store')
                      : businessName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (statusLabel.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (statusColor ?? scheme.primary).withValues(
                      alpha: 0.12,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor ?? scheme.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            context.tr('receipt.fiscalTitle'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 2,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          if (imageUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                onTap: () => _openImage(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    imageUrl,
                    height: compactImage ? 120 : 210,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      height: compactImage ? 120 : 210,
                      color: scheme.surfaceContainerHighest,
                      child: const Icon(Icons.image_not_supported_outlined),
                    ),
                  ),
                ),
              ),
            ),
          _row(context.tr('receipt.fiscalId'), fiscalId),
          _row(context.tr('receipt.amount'), moneyText(amount), bold: true),
          _row(context.tr('receipt.date'),
              createdAt == null ? '—' : dateText(createdAt)),
          if (note.trim().isNotEmpty)
            _row(context.tr('receipt.note'), note.trim()),
          const Divider(height: 18),
          _row(context.tr('receipt.presentedBy'),
              guideName.isEmpty ? '—' : guideName),
          _row(context.tr('auth.phone'), guidePhone.isEmpty ? '—' : guidePhone),
          if (footer != null) ...[
            const SizedBox(height: 8),
            footer!,
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
