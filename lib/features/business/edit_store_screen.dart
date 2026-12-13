import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../map/image_picker_field.dart';
import '../map/location_picker_field.dart';

/// Redaktə olunan bir məhsul sətri.
class _ProductRow {
  _ProductRow({this.id = ''});

  /// Boş id — yeni məhsul.
  final String id;
  final TextEditingController name = TextEditingController();
  final TextEditingController description = TextEditingController();
  final TextEditingController price = TextEditingController();
  String imageUrl = '';

  static String priceText(BizProduct p) {
    final qepik = p.priceQepik;
    if (qepik != null) return (qepik / 100).toStringAsFixed(2);
    return p.price.toStringAsFixed(2);
  }

  factory _ProductRow.from(BizProduct p) {
    final row = _ProductRow(id: p.id);
    row.name.text = p.name;
    row.description.text = p.description;
    row.price.text = _ProductRow.priceText(p);
    row.imageUrl = p.imageUrl;
    return row;
  }

  void dispose() {
    name.dispose();
    description.dispose();
    price.dispose();
  }
}

/// Mağaza sahibi öz mağazasının bütün məlumatını burada dəyişir.
class EditStoreScreen extends StatefulWidget {
  const EditStoreScreen({super.key, required this.biz});

  final Biz biz;

  @override
  State<EditStoreScreen> createState() => _EditStoreScreenState();
}

class _EditStoreScreenState extends State<EditStoreScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _name =
      TextEditingController(text: widget.biz.name);
  late final TextEditingController _description =
      TextEditingController(text: widget.biz.description);
  late final TextEditingController _address =
      TextEditingController(text: widget.biz.address);
  late final TextEditingController _commission = TextEditingController(
    text: _commissionText(widget.biz.rule),
  );

  late String _category = widget.biz.category;
  late String _coverUrl = widget.biz.photoUrl;
  late LatLng _point =
      LatLng(widget.biz.latitude, widget.biz.longitude);
  late final List<_ProductRow> _products = widget.biz.products
      .map(_ProductRow.from)
      .toList(growable: true);

  bool _busy = false;
  bool _mapLocked = false;

  static String _commissionText(CommissionRule? rule) {
    if (rule == null || rule.type != 'percent') return '';
    return rule.value == rule.value.roundToDouble()
        ? rule.value.toStringAsFixed(0)
        : rule.value.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _address.dispose();
    _commission.dispose();
    for (final row in _products) {
      row.dispose();
    }
    super.dispose();
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  void _addProduct() {
    setState(() => _products.add(_ProductRow()));
  }

  void _removeProduct(int index) {
    setState(() {
      final row = _products.removeAt(index);
      row.dispose();
    });
  }

  int? _qepik(String raw) {
    final text = raw.trim().replaceAll(',', '.');
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || value < 0) return null;
    return (value * 100).round();
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final products = <BizProduct>[];
    for (final row in _products) {
      final name = row.name.text.trim();
      if (name.isEmpty) continue;
      final qepik = _qepik(row.price.text);
      if (qepik == null) {
        _toast('"${name}" üçün qiyməti düzgün yazın.');
        return;
      }
      products.add(BizProduct(
        id: row.id,
        name: name,
        description: row.description.text.trim(),
        priceQepik: qepik,
        imageUrl: row.imageUrl,
      ));
    }

    double? commission;
    final rawCommission = _commission.text.trim().replaceAll(',', '.');
    if (rawCommission.isNotEmpty) {
      commission = double.tryParse(rawCommission);
      if (commission == null || commission < 0 || commission > 100) {
        _toast('Komissiya 0–100 arasında olmalıdır.');
        return;
      }
    }

    setState(() => _busy = true);
    try {
      await Api.updateOwnBusiness(
        businessId: widget.biz.id,
        name: _name.text.trim(),
        category: _category,
        address: _address.text.trim(),
        latitude: _point.latitude,
        longitude: _point.longitude,
        description: _description.text.trim(),
        photoUrl: _coverUrl,
        commissionPercent: commission,
        products: products,
      );
      if (!mounted) return;
      _toast('Mağaza yeniləndi.');
      Navigator.of(context).pop(true);
    } catch (e) {
      _toast(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.biz.name.isEmpty ? 'Mağazanı redaktə et' : widget.biz.name),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: const Text('Yadda saxla'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          physics: _mapLocked ? const NeverScrollableScrollPhysics() : null,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (_busy) const LinearProgressIndicator(minHeight: 2),
            TextFormField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Mağazanın adı',
                border: OutlineInputBorder(),
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Adı yazın.'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Kateqoriya (xəritə ikonu)',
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
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Haqqında',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Ünvan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _commission,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Komissiya',
                suffixText: '%',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            ImagePickerField(
              label: 'Mağaza şəkli',
              initialUrl: _coverUrl,
              onChanged: (url) => setState(() => _coverUrl = url),
            ),
            const SizedBox(height: 20),
            Text(
              'Yer',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Xəritəni sürüşdür: mərkəzdəki pin mağazanın yeni yeridir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            LocationPickerField(
              initialCenter: _point,
              onChanged: (point) => _point = point,
              onLockChanged: (locked) {
                if (_mapLocked != locked) {
                  setState(() => _mapLocked = locked);
                }
              },
            ),
            const SizedBox(height: 8),
            PickedPointText(point: _point),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Məhsullar',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: _addProduct,
                  icon: const Icon(Icons.add),
                  label: const Text('Məhsul əlavə et'),
                ),
              ],
            ),
            if (_products.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Mağazanın məhsulu yoxdur.'),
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
                              'Məhsul ${i + 1}',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Məhsulu sil',
                            onPressed: () => _removeProduct(i),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      TextField(
                        controller: _products[i].name,
                        decoration: const InputDecoration(
                          labelText: 'Məhsulun adı',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _products[i].description,
                        decoration: const InputDecoration(
                          labelText: 'Qısa təsvir',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _products[i].price,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Qiymət',
                          suffixText: 'AZN',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ImagePickerField(
                        compact: true,
                        label: 'Məhsul şəkli',
                        initialUrl: _products[i].imageUrl,
                        onChanged: (url) =>
                            setState(() => _products[i].imageUrl = url),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Yadda saxla'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
