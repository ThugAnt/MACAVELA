import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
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
        'receipt_decision' => LuxuryColors.success,
        'store_request' || 'account_request' || 'appeal' => LuxuryColors.gold,
        'profile_edit' => LuxuryColors.warning,
        _ => LuxuryColors.info,
      };

  Widget _tile({
    required IconData icon,
    required Color color,
    required String title,
    required String body,
    String? time,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (time != null) ...[
            const SizedBox(width: 8),
            Text(
              time,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                    Container(
                      width: 68,
                      height: 68,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LuxuryColors.gold.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: LuxuryColors.gold.withValues(alpha: 0.22),
                        ),
                      ),
                      child: const Icon(
                        Icons.notifications_none,
                        size: 32,
                        color: LuxuryColors.gold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('notifications.empty'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            );
          }

          final rows = <Widget>[];
          for (final n in server) {
            rows.add(
              _tile(
                icon: _icon(n.kind),
                color: _color(n.kind, Theme.of(context).colorScheme),
                title: n.title,
                body: n.body,
                time: n.createdAt == null ? null : formatDateTime(n.createdAt!),
              ),
            );
          }
          for (final e in local) {
            final cash = e.kind == AppEventKind.cashOut;
            rows.add(
              _tile(
                icon: cash ? Icons.payments_outlined : Icons.receipt_long,
                color: cash ? LuxuryColors.gold : LuxuryColors.info,
                title: context.tr(e.titleKey, e.params),
                body: context.tr(e.bodyKey, e.params),
                time: formatDateTime(e.at),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Container(
                decoration: BoxDecoration(
                  color: LuxuryColors.card,
                  borderRadius: BorderRadius.circular(LuxuryRadii.lg),
                  border: Border.all(color: LuxuryColors.cardBorder),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 70),
                      rows[i],
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
