import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../map/add_store_screen.dart';
import 'edit_store_screen.dart';

/// Mağaza sahibinin bölməsi: mağazalarını idarə edir.
class ManageStoresScreen extends StatefulWidget {
  const ManageStoresScreen({super.key});

  @override
  State<ManageStoresScreen> createState() => _ManageStoresScreenState();
}

class _ManageStoresScreenState extends State<ManageStoresScreen> {
  late Future<List<Biz>> _future = Api.myBusinessesDetailed();
  late Future<int> _slots = Api.storeSlots();

  void _reload() {
    setState(() {
      _future = Api.myBusinessesDetailed();
      _slots = Api.storeSlots();
    });
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _edit(Biz biz) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => EditStoreScreen(biz: biz)),
    );
    if (saved == true) _reload();
  }

  Future<void> _add(int slots, int count) async {
    if (count >= slots) {
      _toast('1 mağaza limitiniz var. Ayarlardan adminə sorğu göndərin.');
      return;
    }
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddStoreScreen(
          initialCenter: LatLng(40.4093, 49.8671),
          ownerMode: true,
        ),
      ),
    );
    if (added == true) _reload();
  }

  Future<void> _delete(Biz biz) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mağazanı sil'),
        content: Text('${biz.name} silinsin? Bu əməliyyat geri qaytarılmır.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.deleteOwnBusiness(biz.id);
      _toast('Mağaza silindi.');
      _reload();
    } catch (e) {
      _toast(Api.errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mağazalarım'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: FutureBuilder<List<Biz>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(Api.errorText(snap.error!),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Yenidən'),
                    ),
                  ],
                ),
              ),
            );
          }

          final stores = snap.data ?? const <Biz>[];
          return FutureBuilder<int>(
            future: _slots,
            builder: (context, slotSnap) {
              final slots = slotSnap.data ?? 1;
              return RefreshIndicator(
                onRefresh: () async => _reload(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                  children: [
                    Text(
                      'Mağazaların məlumatını dəyişmək üçün mağazanın üstünə '
                      'bas: ad, yer, komissiya, məhsullar, şəkillər və '
                      'qiymətlər.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    if (stores.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Mağazanız yoxdur. Aşağıdaki düymə ilə mağaza '
                            'əlavə edin.',
                          ),
                        ),
                      )
                    else
                      for (final biz in stores)
                        _StoreCard(
                          biz: biz,
                          onEdit: () => _edit(biz),
                          onDelete: () => _delete(biz),
                        ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: () => _add(slots, stores.length),
                      icon: const Icon(Icons.add_business_outlined),
                      label: const Text('Mağaza əlavə et'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'İstifadə olunan mağaza: ${stores.length} / $slots',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  const _StoreCard({
    required this.biz,
    required this.onEdit,
    required this.onDelete,
  });

  final Biz biz;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  Widget _cover(BuildContext context) {
    if (biz.photoUrl.isEmpty) {
      return Container(
        height: 60,
        width: 60,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.storefront),
      );
    }
    return Image.network(
      biz.photoUrl,
      height: 60,
      width: 60,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        height: 60,
        width: 60,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.storefront),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onEdit,
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: _cover(context),
        ),
        title: Text(
          biz.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${biz.categoryLabel} · ${biz.address}'),
            Text(
              '${biz.commissionLabel} · ${biz.products.length} məhsul',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Redaktə et',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Sil',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}
