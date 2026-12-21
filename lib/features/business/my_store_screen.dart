import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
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
    final scheme = Theme.of(context).colorScheme;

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
                child: Text(
                  Api.errorText(snap.error!),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.error),
                ),
              ),
            );
          }

          final stores = snap.data ?? const <AdminBusiness>[];
          if (stores.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.storefront_outlined,
                        size: 56, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('biz.noOwnedStores'),
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('biz.noOwnedStoresHint'),
                      style: Theme.of(context).textTheme.bodySmall,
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
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
            children: [
              if (stores.length > 1) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(
                    context.tr('biz.selectStore'),
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              for (final store in stores)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: _StoreThumb(url: store.photoUrl),
                    title: Text(
                      store.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      store.address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _typeLabel(context, store.displayCategory),
                        style: TextStyle(
                          color: scheme.onPrimaryContainer,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    onTap: () => _openStore(store),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StoreThumb extends StatelessWidget {
  const _StoreThumb({required this.url, this.size = 48});

  final String url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: scheme.surfaceContainerHighest,
        child: url.isEmpty
            ? Icon(Icons.storefront, color: scheme.primary)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Icon(Icons.storefront, color: scheme.primary),
              ),
      ),
    );
  }
}
