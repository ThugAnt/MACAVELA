import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../data/admin_api.dart';
import '../../data/supabase_api.dart';
import '../map/image_picker_field.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';

/// Admin: mağazaların siyahısı, axtarış, dondurma və silmə.
class ManageStoresScreen extends StatefulWidget {
  const ManageStoresScreen({super.key});

  @override
  State<ManageStoresScreen> createState() => _ManageStoresScreenState();
}

class _ManageStoresScreenState extends State<ManageStoresScreen> {
  late Future<List<AdminBusiness>> _future = AdminApi.businesses();
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() => _future = AdminApi.businesses());
  }

  List<AdminBusiness> _filtered(List<AdminBusiness> stores) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return stores;
    return stores
        .where((s) =>
            s.name.toLowerCase().contains(query) ||
            s.address.toLowerCase().contains(query) ||
            s.category.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _open(AdminBusiness store) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ManageStoreDetailScreen(store: store),
      ),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('admin.manageStores')),
        actions: [
          IconButton(
            tooltip: context.tr('common.refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: context.tr('stores.searchHint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.trim().isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr('users.clear'),
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          setState(() => _query = '');
                        },
                      ),
                filled: true,
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(26),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<AdminBusiness>>(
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
                final all = snap.data ?? const <AdminBusiness>[];
                if (all.isEmpty) {
                  return Center(child: Text(context.tr('stores.empty')));
                }
                final stores = _filtered(all);
                if (stores.isEmpty) {
                  return Center(child: Text(context.tr('stores.notFound')));
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
                  itemCount: stores.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final store = stores[i];
                    return LuxuryCard(padding: EdgeInsets.zero, 
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: _StoreThumb(url: store.photoUrl),
                        title: Text(
                          store.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              [
                                store.category,
                                store.address,
                                context.tr('stores.productCount',
                                    {'count': '${store.products.length}'}),
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            _StoreStatusChip(store: store),
                          ],
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(store),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Mağazanın məlumatları, statusu və məhsulları.
class ManageStoreDetailScreen extends StatefulWidget {
  const ManageStoreDetailScreen({super.key, required this.store});

  final AdminBusiness store;

  @override
  State<ManageStoreDetailScreen> createState() =>
      _ManageStoreDetailScreenState();
}

class _ManageStoreDetailScreenState extends State<ManageStoreDetailScreen> {
  late AdminBusiness _store = widget.store;
  bool _busy = false;

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _snack(done);
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setStatus(String status) async {
    await _run(() async {
      await AdminApi.setBusinessStatus(_store.id, status: status);
      if (!mounted) return;
      setState(() => _store = _store.copyWith(status: status));
    }, context.tr(status == 'frozen'
        ? 'stores.frozenDone'
        : 'stores.activeDone'));
  }

  Future<void> _deleteStore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('biz.deleteStore')),
        content: Text(
          context.tr('stores.deleteConfirm', {'name': _store.name}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await AdminApi.setBusinessStatus(_store.id, status: 'deleted');
      if (!mounted) return;
      // Mağaza serverdən silindi: siyahıya qayıdırıq.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto(String url) async {
    try {
      await AdminApi.setBusinessPhoto(_store.id, url);
      if (!mounted) return;
      setState(() {
        _store = AdminBusiness(
          id: _store.id,
          name: _store.name,
          category: _store.category,
          address: _store.address,
          description: _store.description,
          photoUrl: url,
          status: _store.status,
          products: _store.products,
        );
      });
      _snack(context.tr(
          url.isEmpty ? 'users.avatarDeleted' : 'stores.photoUpdated'));
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    }
  }

  Future<void> _editProduct([AdminProduct? product]) async {
    final draft = await showModalBottomSheet<_ProductDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProductForm(product: product),
    );
    if (draft == null) return;

    await _run(() async {
      if (product == null) {
        final created = await AdminApi.addProduct(
          businessId: _store.id,
          name: draft.name,
          description: draft.description,
          priceQepik: draft.priceQepik,
          imageUrl: draft.imageUrl,
        );
        if (!mounted) return;
        setState(() {
          _store = _store.copyWith(
            products: [..._store.products, created],
          );
        });
      } else {
        await AdminApi.updateProduct(
          product.id,
          name: draft.name,
          description: draft.description,
          priceQepik: draft.priceQepik,
          imageUrl: draft.imageUrl,
        );
        if (!mounted) return;
        setState(() {
          _store = _store.copyWith(products: [
            for (final p in _store.products)
              if (p.id == product.id)
                AdminProduct(
                  id: p.id,
                  name: draft.name,
                  description: draft.description,
                  priceQepik: draft.priceQepik,
                  imageUrl: draft.imageUrl,
                )
              else
                p,
          ]);
        });
      }
    }, context.tr(
        product == null ? 'stores.productAdded' : 'stores.productUpdated'));
  }

  Future<void> _deleteProduct(AdminProduct product) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('stores.deleteProduct')),
        content: Text(
            context.tr('stores.deleteProductConfirm', {'name': product.name})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.delete')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await AdminApi.deleteProduct(product.id);
      if (!mounted) return;
      setState(() {
        _store = _store.copyWith(
          products:
              _store.products.where((p) => p.id != product.id).toList(),
        );
      });
    }, context.tr('stores.productDeleted'));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(true);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_store.name)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Row(
              children: [
                _StoreThumb(url: _store.photoUrl, size: 62),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _store.name,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          _store.category,
                          _store.address,
                        ].where((e) => e.isNotEmpty).join(' • '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      _StoreStatusChip(store: _store),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ImagePickerField(
              label: context.tr('add.coverShort'),
              initialUrl: _store.photoUrl,
              onChanged: _changePhoto,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: _busy || _store.deleted
                        ? null
                        : () => _setStatus(
                            _store.frozen ? 'active' : 'frozen'),
                    icon: Icon(
                      _store.frozen ? Icons.lock_open : Icons.ac_unit,
                      size: 18,
                    ),
                    label: Text(context.tr(
                        _store.frozen ? 'stores.activate' : 'stores.freeze')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed:
                        _busy || _store.deleted ? null : _deleteStore,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(context.tr('common.delete')),
                  ),
                ),
              ],
            ),
            Divider(height: 32, color: scheme.outlineVariant),
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('stores.productsCount',
                        {'count': '${_store.products.length}'}),
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy || _store.deleted
                      ? null
                      : () => _editProduct(),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(context.tr('stores.add')),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (_store.products.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  context.tr('stores.noProducts'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            for (final product in _store.products)
              LuxuryCard(padding: EdgeInsets.zero, 
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: _ProductThumb(url: product.imageUrl),
                  title: Text(
                    product.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(product.priceText),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: context.tr('stores.edit'),
                        onPressed: _busy || _store.deleted
                            ? null
                            : () => _editProduct(product),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: context.tr('common.delete'),
                        onPressed: _busy || _store.deleted
                            ? null
                            : () => _deleteProduct(product),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              ),
            if (_store.deleted)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.tr('stores.deletedNote'),
                  style: TextStyle(color: scheme.error, fontSize: 12),
                ),
              ),
          ],
        ),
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

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 44,
        height: 44,
        color: scheme.surfaceContainerHighest,
        child: url.isEmpty
            ? Icon(Icons.shopping_bag_outlined, color: scheme.primary)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Icon(Icons.shopping_bag_outlined, color: scheme.primary),
              ),
      ),
    );
  }
}

class _StoreStatusChip extends StatelessWidget {
  const _StoreStatusChip({required this.store});

  final AdminBusiness store;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = store.deleted
        ? scheme.error
        : store.frozen
            ? LuxuryColors.warning
            : scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        store.statusLabel,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ProductDraft {
  const _ProductDraft({
    required this.name,
    required this.description,
    required this.priceQepik,
    required this.imageUrl,
  });

  final String name;
  final String description;
  final int priceQepik;
  final String imageUrl;
}

/// Məhsul əlavə etmə / redaktə forması.
class _ProductForm extends StatefulWidget {
  const _ProductForm({this.product});

  final AdminProduct? product;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  late final TextEditingController _name =
      TextEditingController(text: widget.product?.name ?? '');
  late final TextEditingController _description =
      TextEditingController(text: widget.product?.description ?? '');
  late final TextEditingController _price = TextEditingController(
    text: widget.product == null
        ? ''
        : (widget.product!.priceQepik / 100).toStringAsFixed(2),
  );
  late String _imageUrl = widget.product?.imageUrl ?? '';
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.tr('stores.productNameRequired'));
      return;
    }
    final raw = _price.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(raw.isEmpty ? '0' : raw);
    if (amount == null || amount < 0) {
      setState(() => _error = context.tr('stores.priceInvalid'));
      return;
    }
    Navigator.of(context).pop(
      _ProductDraft(
        name: name,
        description: _description.text.trim(),
        priceQepik: (amount * 100).round(),
        imageUrl: _imageUrl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr(widget.product == null
                  ? 'sheet.newProduct'
                  : 'stores.editProduct'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: InputDecoration(
                labelText: context.tr('add.productName'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _description,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: context.tr('stores.info'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _price,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.tr('add.price'),
                suffixText: 'AZN',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ImagePickerField(
              label: context.tr('add.productImageShort'),
              initialUrl: _imageUrl,
              onChanged: (url) => setState(() => _imageUrl = url),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _submit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(context.tr(
                    widget.product == null ? 'stores.add' : 'add.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
