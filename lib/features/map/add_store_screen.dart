import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/admin_store_store.dart';
import '../../data/supabase_api.dart';
import '../../models/business.dart';
import '../../models/product.dart';
import 'image_picker_field.dart';

class _ProductInput {
  final TextEditingController name = TextEditingController();
  final TextEditingController price = TextEditingController();
  String imageUrl = '';

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

/// Yalnız admin hesabı üçün: yeni mağaza əlavə etmə ekranı.
class AddStoreScreen extends StatefulWidget {
  const AddStoreScreen({super.key, required this.initialCenter});

  final LatLng initialCenter;

  @override
  State<AddStoreScreen> createState() => _AddStoreScreenState();
}

class _AddStoreScreenState extends State<AddStoreScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final MapController _picker = MapController();

  final TextEditingController _name = TextEditingController();
  final TextEditingController _info = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _commission = TextEditingController();
  String _coverUrl = '';
  String _category = 'shop';

  final List<_ProductInput> _products = [_ProductInput()];

  late final ValueNotifier<LatLng> _picked =
      ValueNotifier<LatLng>(widget.initialCenter);

  @override
  void dispose() {
    _name.dispose();
    _info.dispose();
    _address.dispose();
    _commission.dispose();
    _picked.dispose();
    for (final row in _products) {
      row.dispose();
    }
    super.dispose();
  }

  void _addProductRow() {
    setState(() => _products.add(_ProductInput()));
  }

  void _removeProductRow(int index) {
    setState(() {
      final row = _products.removeAt(index);
      row.dispose();
    });
  }

  String _percentText(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final commission =
        double.parse(_commission.text.trim().replaceAll(',', '.'));
    final products = <Product>[];
    for (final row in _products) {
      final name = row.name.text.trim();
      if (name.isEmpty) continue;
      final rawPrice = row.price.text.trim().replaceAll(',', '.');
      products.add(Product(
        id: 'admin-p-${DateTime.now().microsecondsSinceEpoch}-${products.length}',
        name: name,
        price: Money.parse(rawPrice.isEmpty ? '0' : rawPrice),
        imageUrl: row.imageUrl,
      ));
    }

    final store = Business(
      id: 'admin-${DateTime.now().millisecondsSinceEpoch}',
      name: _name.text.trim(),
      category: _category,
      address: _address.text.trim(),
      latitude: _picked.value.latitude,
      longitude: _picked.value.longitude,
      commissionLabel: '${_percentText(commission)}%',
      commissionPercent: commission,
      description: _info.text.trim(),
      imageUrl: _coverUrl,
      products: products,
    );

    // Server sessiyası varsa, mağazanı Supabase-ə yaz (bütün istifadəçilər görsün).
    if (Api.user != null) {
      try {
        final row = await Api.insertBusiness(
          name: store.name,
          category: store.category,
          address: store.address,
          latitude: store.latitude,
          longitude: store.longitude,
          description: store.description,
          photoUrl: store.imageUrl,
          commissionPercent: commission,
          products: store.products,
        );
        if (row != null) {
          if (!mounted) return;
          Navigator.of(context).pop(true);
          return;
        }
      } catch (error) {
        // Server yazma alınmadı — istifadəçiyə xətanı göstər, yerli saxla.
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Mağaza serverə yazılmadı: $error'),
              duration: const Duration(seconds: 8),
            ),
          );
        }
      }
    }

    await AdminStores.add(store);

    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('add.title')),
        actions: [
          TextButton(onPressed: _save, child: Text(context.tr('add.save'))),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: scheme.onSecondaryContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Əlavə etdiyiniz mağaza və şəkillər bütün '
                        'istifadəçilərə görünür.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.tr('add.name'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? context.tr('add.nameRequired')
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Kateqoriya',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'shop', child: Text('Mağaza')),
                DropdownMenuItem(value: 'restaurant', child: Text('Restoran')),
                DropdownMenuItem(value: 'souvenir', child: Text('Suvenir')),
                DropdownMenuItem(value: 'transport', child: Text('Nəqliyyat')),
                DropdownMenuItem(value: 'other', child: Text('Digər')),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _info,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.tr('add.info'),
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: InputDecoration(
                labelText: context.tr('add.address'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _commission,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.tr('add.commission'),
                suffixText: '%',
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                final raw = (value ?? '').trim().replaceAll(',', '.');
                final number = double.tryParse(raw);
                if (number == null) return context.tr('add.commissionInvalid');
                if (number < 0 || number > 100) {
                  return context.tr('add.commissionRange');
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            ImagePickerField(
              label: 'Mağaza şəkli',
              onChanged: (url) => _coverUrl = url,
            ),
            const SizedBox(height: 20),
            Text(
              context.tr('add.location'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('add.locationHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 220,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    FlutterMap(
                      mapController: _picker,
                      options: MapOptions(
                        initialCenter: widget.initialCenter,
                        initialZoom: 15,
                        minZoom: 3,
                        maxZoom: 19,
                        onPositionChanged: (camera, hasGesture) {
                          _picked.value = camera.center;
                        },
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'az.macavela.macavela',
                          maxZoom: 19,
                        ),
                        const RichAttributionWidget(
                          attributions: [
                            TextSourceAttribution('© OpenStreetMap contributors'),
                          ],
                        ),
                      ],
                    ),
                    IgnorePointer(
                      child: Icon(
                        Icons.location_pin,
                        size: 44,
                        color: scheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<LatLng>(
              valueListenable: _picked,
              builder: (context, point, _) => Text(
                context.tr('add.picked', {
                  'lat': point.latitude.toStringAsFixed(5),
                  'lng': point.longitude.toStringAsFixed(5),
                }),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(context.tr('add.products'),
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                TextButton.icon(
                  onPressed: _addProductRow,
                  icon: const Icon(Icons.add),
                  label: Text(context.tr('add.addProduct')),
                ),
              ],
            ),
            for (var i = 0; i < _products.length; i++)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr('add.productN', {'n': '${i + 1}'}),
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          if (_products.length > 1)
                            IconButton(
                              tooltip: context.tr('add.delete'),
                              onPressed: () => _removeProductRow(i),
                              icon: const Icon(Icons.delete_outline),
                            ),
                        ],
                      ),
                      TextFormField(
                        controller: _products[i].name,
                        decoration: InputDecoration(
                          labelText: context.tr('add.productName'),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _products[i].price,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: context.tr('add.price'),
                          suffixText: 'AZN',
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final raw = (value ?? '').trim().replaceAll(',', '.');
                          if (raw.isEmpty) return null;
                          return double.tryParse(raw) == null
                              ? context.tr('add.priceInvalid')
                              : null;
                        },
                      ),
                      const SizedBox(height: 10),
                      ImagePickerField(
                        compact: true,
                        label: 'Məhsul şəkli',
                        initialUrl: _products[i].imageUrl,
                        onChanged: (url) => _products[i].imageUrl = url,
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _save,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(context.tr('add.submit')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
