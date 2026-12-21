import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/app_events.dart';
import '../../data/notifications_api.dart';

/// Bildirişlər: serverdən gələn bildirişlər (çek, mağaza, hesab, profil)
/// və telefondakı hadisələr bir siyahıda.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<AppNotification>> _future = _load();

  Future<List<AppNotification>> _load() async {
    final items = await NotificationsApi.list();
    // Ekran açılanda bildirişlər oxunmuş sayılır.
    await NotificationsApi.markAllRead();
    return items;
  }

  void _reload() => setState(() => _future = _load());

  IconData _icon(String kind) => switch (kind) {
        'receipt_request' => Icons.receipt_long,
        'receipt_decision' => Icons.fact_check_outlined,
        'store_request' => Icons.add_business_outlined,
        'account_request' => Icons.person_add_alt,
        'extension_request' => Icons.event_repeat,
        'appeal' => Icons.support_agent_outlined,
        'profile_edit' => Icons.manage_accounts_outlined,
        _ => Icons.notifications_outlined,
      };

  Color _color(String kind, ColorScheme scheme) => switch (kind) {
        'receipt_decision' => const Color(0xFF2F9E44),
        'store_request' || 'account_request' || 'appeal' => scheme.primary,
        'profile_edit' => const Color(0xFFE8590C),
        _ => scheme.secondary,
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('notifications.title')),
        actions: [
          IconButton(
            tooltip: context.tr('common.refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<AppNotification>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final server = snap.data ?? const <AppNotification>[];
          final local = AppEvents.items.value;

          if (server.isEmpty && local.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_none,
                        size: 48, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text(context.tr('notifications.empty'),
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            itemCount: server.length + local.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              if (i < server.length) {
                final n = server[i];
                final color = _color(n.kind, scheme);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.12),
                    child: Icon(_icon(n.kind), color: color),
                  ),
                  title: Text(
                    n.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(n.body),
                  trailing: n.createdAt == null
                      ? null
                      : Text(
                          formatDateTime(n.createdAt!),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                );
              }
              final e = local[i - server.length];
              final cash = e.kind == AppEventKind.cashOut;
              final color = cash ? scheme.primary : scheme.secondary;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.12),
                  child: Icon(
                    cash ? Icons.payments_outlined : Icons.receipt_long,
                    color: color,
                  ),
                ),
                title: Text(
                  context.tr(e.titleKey, e.params),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(context.tr(e.bodyKey, e.params)),
                trailing: Text(
                  formatDateTime(e.at),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              );
            },
          );
        },
      ),
    );
  }
}
