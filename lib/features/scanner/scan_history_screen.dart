import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/scan_history.dart';

/// Skan tarixçəsi: bütün QR/barkod və NFC oxunuşları, telefonda saxlanılır.
class ScanHistoryScreen extends StatelessWidget {
  const ScanHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('scanner.history')),
        actions: [
          ValueListenableBuilder<List<ScanEntry>>(
            valueListenable: ScanHistory.entries,
            builder: (context, items, _) => IconButton(
              tooltip: context.tr('scanner.clearHistory'),
              onPressed: items.isEmpty ? null : () => _clear(context),
              icon: const Icon(Icons.delete_outline),
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<ScanEntry>>(
        valueListenable: ScanHistory.entries,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.qr_code_2,
                      size: 48,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('scanner.historyEmpty'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final entry = items[i];
              final isNfc = entry.kind == ScanKind.nfc;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    isNfc ? Icons.contactless_outlined : Icons.qr_code_2,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${entry.typeLabel.isEmpty ? '' : '${entry.typeLabel} • '}'
                  '${formatDateTime(entry.at)}',
                ),
                trailing: SizedBox(
                  width: 110,
                  child: Text(
                    entry.code,
                    textAlign: TextAlign.right,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                onTap: () => _showDetails(context, entry),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _clear(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('scanner.clearHistory')),
        content: Text(context.tr('scanner.clearHistoryAsk')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr('scanner.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr('scanner.clear')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ScanHistory.clear();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('scanner.historyCleared'))),
      );
    }
  }

  void _showDetails(BuildContext context, ScanEntry entry) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              entry.title,
              style: Theme.of(sheetContext)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              '${entry.kind == ScanKind.nfc ? 'NFC' : entry.typeLabel} • '
              '${formatDateTime(entry.at)}',
              style: Theme.of(sheetContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            SelectableText(
              entry.code,
              style: Theme.of(sheetContext).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                child: Text(context.tr('scanner.close')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
