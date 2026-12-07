import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/app_events.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

class _Activity {
  const _Activity({
    required this.title,
    required this.body,
    required this.at,
    required this.icon,
    required this.color,
  });

  final String title;
  final String body;
  final DateTime? at;
  final IconData icon;
  final Color color;
}

/// Bildirişlər: çek statusları və çıxarış sorğuları üzrə tətbiqdaxili xəbərlər.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late Future<List<_Activity>> _future = _load();

  Future<List<_Activity>> _load() async {
    final list = <_Activity>[];
    final txns = await Api.guideTransactions();
    for (final t in txns) {
      final (title, color) = switch (t.status) {
        'approved' => ('Çek təsdiqləndi', const Color(0xFF2F9E44)),
        'rejected' => ('Çek rədd edildi', const Color(0xFFC92A2A)),
        'reversed' => ('Çek geri çevrildi', const Color(0xFFC92A2A)),
        'paid' => ('Komissiya ödənildi', const Color(0xFF2F9E44)),
        _ => ('Çek göndərildi', const Color(0xFFE8590C)),
      };
      final commission = t.commission == null
          ? ''
          : ' · komissiya ${moneyText(t.commission)}';
      list.add(_Activity(
        title: title,
        body: '${t.businessName} · ${moneyText(t.gross)}$commission',
        at: t.createdAt,
        icon: Icons.receipt_long,
        color: color,
      ));
    }

    final payouts = await Api.payouts();
    for (final p in payouts) {
      list.add(_Activity(
        title: 'Çıxarış sorğusu',
        body: '${moneyText(p['amount'])} · ${_payoutStatus(p['status'])}',
        at: DateTime.tryParse('${p['created_at'] ?? ''}'),
        icon: Icons.savings_outlined,
        color: const Color(0xFF1C7ED6),
      ));
    }

    list.sort((a, b) {
      final da = a.at ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = b.at ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return list;
  }

  static String _payoutStatus(Object? status) {
    switch ('$status') {
      case 'paid':
        return 'Ödənilib';
      case 'processing':
        return 'İcradadır';
      case 'failed':
        return 'Alınmadı';
      default:
        return 'Sorğu göndərilib';
    }
  }

  void _reload() => setState(() => _future = _load());

  /// Admin rejimində bildirişlər serverdən deyil, telefondakı hadisələrdən
  /// (yeni çek, nağdlaşdırma) gəlir.
  Widget _localScreen(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('notifications.title')),
        actions: [
          ValueListenableBuilder<List<AppEvent>>(
            valueListenable: AppEvents.items,
            builder: (context, items, _) => IconButton(
              tooltip: context.tr('notifications.markAllRead'),
              onPressed: items.isEmpty ? null : AppEvents.markAllRead,
              icon: const Icon(Icons.done_all),
            ),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<AppEvent>>(
        valueListenable: AppEvents.items,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_none,
                        size: 48, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('notifications.empty'),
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
              final e = items[i];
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

  @override
  Widget build(BuildContext context) {
    if (ApiClient.instance.isAdmin) return _localScreen(context);

    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bildirişlər'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<_Activity>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(Api.errorText(snap.error!),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                        onPressed: _reload, child: const Text('Yenidən')),
                  ],
                ),
              ),
            );
          }
          final items = snap.data ?? const <_Activity>[];
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.notifications_none,
                        size: 48, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    const Text('Hələ bildiriş yoxdur.',
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final e = items[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: e.color.withValues(alpha: 0.12),
                  child: Icon(e.icon, color: e.color),
                ),
                title: Text(e.title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(e.body),
                trailing: e.at == null
                    ? null
                    : Text(dateText(e.at),
                        style: Theme.of(context).textTheme.bodySmall),
              );
            },
          );
        },
      ),
    );
  }
}
