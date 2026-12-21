import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../data/admin_api.dart';
import '../../data/supabase_api.dart';
import '../profile/manage_stores_screen.dart';

/// Mağaza sahibinin öz mağazalarını idarə etdiyi bölmə.
/// Bir mağaza varsa birbaşa onun məlumatları açılır; iki və daha çox
/// mağaza varsa seçim siyahısı göstərilir.
class MyStoreScreen extends StatefulWidget {
  const MyStoreScreen({super.key});

  @override
  State<MyStoreScreen> createState() => _MyStoreScreenState();
}

class _MyStoreScreenState extends State<MyStoreScreen> {
  late Future<List<AdminBusiness>> _future = _load();
  bool _autoOpened = false;

  Future<List<AdminBusiness>> _load() async {
    final mine = await Api.myBusinesses();
    final all = await AdminApi.businesses();
    final ids = mine.map((b) => b.id).toSet();
    final owned = all.where((s) => ids.contains(s.id)).toList()
      ..sort((a, b) =>
          a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return owned;
  }

  void _reload() {
    setState(() => _future = _load());
  }

  Future<void> _openStore(AdminBusiness store) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ManageStoreDetailScreen(store: store),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  String _typeLabel(BuildContext context, String category) {
    const known = <String>{
      'restaurant',
      'pub',
      'cafe',
      'shop',
      'souvenir',
      'transport',
      'other',
    };
    if (known.contains(category)) {
      return context.tr('cat.$category');
    }
    return category.isEmpty ? context.tr('cat.other') : category;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('biz.myStore')),
        actions: [
          IconButton(
            tooltip: context.tr('common.refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<AdminBusiness>>(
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
                    Icon(Icons.cloud_off_outlined,
                        size: 44, color: scheme.error),
                    const SizedBox(height: 12),
                    Text(
                      Api.errorText(snap.error!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.error),
                    ),
                  ],
                ),
              ),
            );
          }

          final stores = snap.data ?? const <AdminBusiness>[];
          if (stores.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0x122EE6D6),
                        border: Border.fromBorderSide(
                          BorderSide(color: Color(0x332EE6D6)),
                        ),
                      ),
                      child: const Icon(
                        Icons.storefront_outlined,
                        size: 34,
                        color: LuxuryColors.turquoise,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      context.tr('biz.noOwnedStores'),
                      style: theme.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('biz.noOwnedStoresHint'),
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          if (stores.length == 1 && !_autoOpened) {
            _autoOpened = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _openStore(stores.first);
            });
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
            children: [
              if (stores.length > 1) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('biz.selectStore'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x1A2EE6D6),
                          borderRadius:
                              BorderRadius.circular(LuxuryRadii.pill),
                          border: Border.all(color: const Color(0x332EE6D6)),
                        ),
                        child: Text(
                          '${stores.length}',
                          style: const TextStyle(
                            color: LuxuryColors.turquoise,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              for (final store in stores) _storeCard(context, store),
            ],
          );
        },
      ),
    );
  }

  Widget _storeCard(BuildContext context, AdminBusiness store) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => _openStore(store),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: LuxuryColors.cardBorder),
            ),
            child: Row(
              children: [
                _StoreThumb(url: store.photoUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        store.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        store.address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(LuxuryRadii.pill),
                        ),
                        child: Text(
                          _typeLabel(context, store.displayCategory),
                          style: TextStyle(
                            color: scheme.onSecondaryContainer,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x14FFFFFF),
                  ),
                  child: const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoreThumb extends StatelessWidget {
  const _StoreThumb({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 52,
        height: 52,
        color: scheme.surfaceContainerHighest,
        child: url.isEmpty
            ? const Icon(Icons.storefront, color: LuxuryColors.turquoise)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.storefront, color: LuxuryColors.turquoise),
              ),
      ),
    );
  }
}
