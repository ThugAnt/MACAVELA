import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_settings.dart';
import '../../core/money.dart';
import '../../data/supabase_api.dart';
import '../../models/business.dart';
import '../../models/product.dart';
import 'app_map.dart';
import 'image_picker_field.dart';
import 'map_pin.dart';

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
  const AddStoreScreen({
    super.key,
    required this.initialCenter,
    this.ownerMode = false,
  });

  final LatLng initialCenter;

  /// Mağaza sahibi öz mağazasını əlavə edir. Komissiyanı admin təyin edir.
  final bool ownerMode;

  @override
  State<AddStoreScreen> createState() => _AddStoreScreenState();
}

class _AddStoreScreenState extends State<AddStoreScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final AppMapController _picker = AppMapController();

  final TextEditingController _name = TextEditingController();
  final TextEditingController _info = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _commission = TextEditingController();
  String _coverUrl = '';
  String _category = 'shop';

  /// Xəritəyə toxunulanda səhifənin şaquli sürüşməsini dayandırır,
  /// ki sürüşdürmə xəritəyə ötürülsün.
  bool _mapLocked = false;

  /// Seçilmiş xəritə stikeri (kateqoriya ilə eyni açardır).
  String _pin = 'shop';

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

  /// Kiçik kataloq açır: admin mağaza üçün xəritə görüntüsünü seçir.
  Future<void> _pickMapPin() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xəritə görüntüsü təyin et',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Mağaza xəritədə bu stikerlə görünəcək.',
              style: Theme.of(sheetContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: <Widget>[
                for (final style in kMapPinStyles)
                  _PinCatalogTile(
                    style: style,
                    selected: style.key == _pin,
                    onTap: () => Navigator.of(sheetContext).pop(style.key),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pin = picked;
      _category = picked;
    });
  }

  String _percentText(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final commission = widget.ownerMode
        ? null
        : double.parse(_commission.text.trim().replaceAll(',', '.'));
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
      commissionLabel: commission == null ? '' : '${_percentText(commission)}%',
      commissionPercent: commission ?? 0,
      description: _info.text.trim(),
      imageUrl: _coverUrl,
      products: products,
    );

    // Mağaza mütləq serverə yazılır ki, bütün istifadəçilər görsün.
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
        linkToOwner: widget.ownerMode,
      );
      if (row == null) {
        throw Exception('Server mağazanı qəbul etmədi.');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mağaza serverə yazıldı.')),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      // Serverə yazılmadısa, istifadəçiyə xətanı göstər və ekranı bağlama.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Mağaza serverə yazılmadı: $error'),
          duration: const Duration(seconds: 8),
        ),
      );
    }
  }

  /// Seçilmiş stikeri göstərən düymə. Toxunanda kataloq açılır.
  Widget _mapPinField(ColorScheme scheme) {
    final style = mapPinStyleFor(_pin);
    return OutlinedButton(
      onPressed: _pickMapPin,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: style.color, width: 2.5),
            ),
            child: Icon(style.icon, size: 22, color: style.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Xəritə görüntüsü təyin et',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  style.label,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Icon(Icons.grid_view, color: scheme.primary),
        ],
      ),
    );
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
          physics: _mapLocked ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        color: scheme.onSecondaryContainer),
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
                DropdownMenuItem(value: 'restaurant', child: Text('Restoran')),
                DropdownMenuItem(value: 'pub', child: Text('Pub / bar')),
                DropdownMenuItem(value: 'cafe', child: Text('Kafe')),
                DropdownMenuItem(value: 'shop', child: Text('Mağaza')),
                DropdownMenuItem(value: 'souvenir', child: Text('Suvenir')),
                DropdownMenuItem(value: 'transport', child: Text('Nəqliyyat')),
                DropdownMenuItem(value: 'other', child: Text('Digər')),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() {
                    _category = value;
                    _pin = value;
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            _mapPinField(scheme),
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
            if (!widget.ownerMode) ...[
              TextFormField(
                controller: _commission,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: context.tr('add.commission'),
                  suffixText: '%',
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  final raw = (value ?? '').trim().replaceAll(',', '.');
                  final number = double.tryParse(raw);
                  if (number == null) {
                    return context.tr('add.commissionInvalid');
                  }
                  if (number < 0 || number > 100) {
                    return context.tr('add.commissionRange');
                  }
                  return null;
                },
              ),
            ],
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
              child: Listener(
                onPointerDown: (_) {
                  if (!_mapLocked) setState(() => _mapLocked = true);
                },
                onPointerUp: (_) {
                  if (_mapLocked) setState(() => _mapLocked = false);
                },
                onPointerCancel: (_) {
                  if (_mapLocked) setState(() => _mapLocked = false);
                },
                child: SizedBox(
                  height: 220,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AppMap(
                        controller: _picker,
                        center: widget.initialCenter,
                        zoom: 15,
                        minZoom: 3,
                        maxZoom: 19,
                        onCameraIdle: () {
                          final center = _picker.center;
                          if (center != null) _picked.value = center;
                        },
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
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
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

/// Kataloqda bir stiker: dairə ikon və ad.
class _PinCatalogTile extends StatelessWidget {
  const _PinCatalogTile({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final MapPinStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: selected
              ? style.color.withValues(alpha: 0.12)
              : Colors.transparent,
          border: Border.all(
            color: selected ? style.color : const Color(0xFFDDE1E6),
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 44,
              width: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: style.color, width: 2.5),
              ),
              child: Icon(style.icon, size: 24, color: style.color),
            ),
            const SizedBox(height: 6),
            Text(
              style.label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
