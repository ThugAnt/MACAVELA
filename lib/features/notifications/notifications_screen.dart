import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/app_events.dart';

/// Bildirişlər bölməsi: yeni komissiya/çek və nağdlaşdırma hadisələri.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('notifications.title')),
        actions: [
          ValueListenableBuilder<List<AppEvent>>(
            valueListenable: AppEvents.items,
            builder: (context, items, _) => Row(
              children: [
                if (items.any((e) => !e.read))
                  IconButton(
                    tooltip: context.tr('notifications.markAllRead'),
                    onPressed: AppEvents.markAllRead,
                    icon: const Icon(Icons.done_all),
                  ),
                IconButton(
                  tooltip: context.tr('notifications.clear'),
                  onPressed: items.isEmpty ? null : AppEvents.clear,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<AppEvent>>(
        valueListenable: AppEvents.items,
        builder: (context, items, _) {
          return Column(
            children: [
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.notifications_none,
                                size: 48,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                context.tr('notifications.empty'),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final event = items[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: event.read
                                  ? scheme.surfaceContainerHighest
                                  : scheme.primaryContainer,
                              child: Icon(
                                event.kind == AppEventKind.cashOut
                                    ? Icons.savings_outlined
                                    : Icons.receipt_long,
                                color: event.read
                                    ? scheme.onSurfaceVariant
                                    : scheme.onPrimaryContainer,
                              ),
                            ),
                            title: Text(
                              context.tr(event.titleKey),
                              style: TextStyle(
                                fontWeight: event.read
                                    ? FontWeight.normal
                                    : FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              context.tr(event.bodyKey, event.params),
                            ),
                            trailing: Text(
                              formatDateTime(event.at),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          );
                        },
                      ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Text(
                  context.tr('notifications.inAppNote'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
