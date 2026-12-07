import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

const _baku = LatLng(40.3777, 49.8920);

class MapHomeScreen extends StatefulWidget {
  const MapHomeScreen({super.key, required this.readOnly, required this.me});

  final bool readOnly;
  final GuideInfo me;

  @override
  State<MapHomeScreen> createState() => _MapHomeScreenState();
}

class _MapHomeScreenState extends State<MapHomeScreen> {
  final MapController _map = MapController();
  final TextEditingController _search = TextEditingController();

  late Future<List<Biz>> _future = Api.businesses();
  List<Biz> _all = const [];
  String _category = 'all';
  Biz? _selected;
  LatLng? _myPosition;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() => _future = Api.businesses());
  }

  Future<void> _locate() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Məkan icazəsi verilmədi.'),
          ));
        }
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final point = LatLng(pos.latitude, pos.longitude);
      setState(() => _myPosition = point);
      _map.move(point, 15);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Məkan tapılmadı.'),
        ));
      }
    }
  }

  List<Biz> get _visible {
    final q = _search.text.trim().toLowerCase();
    return _all.where((b) {
      if (_category != 'all' && b.category != _category) return false;
      if (q.isEmpty) return true;
      return b.name.toLowerCase().contains(q) ||
          b.address.toLowerCase().contains(q);
    }).toList();
  }

  static Color _color(String category) {
    switch (category) {
      case 'restaurant':
        return const Color(0xFFE8590C);
      case 'shop':
        return const Color(0xFF1C7ED6);
      case 'souvenir':
        return const Color(0xFF7048E8);
      case 'transport':
        return const Color(0xFF2F9E44);
      default:
        return const Color(0xFF495057);
    }
  }

  static IconData _icon(String category) {
    switch (category) {
      case 'restaurant':
        return Icons.restaurant;
      case 'shop':
        return Icons.storefront;
      case 'souvenir':
        return Icons.redeem;
      case 'transport':
        return Icons.directions_car;
      default:
        return Icons.place;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Biz>>(
      future: _future,
      builder: (context, snap) {
        if (snap.hasData) _all = snap.data!;
        final items = _visible;

        return Stack(
          children: [
            FlutterMap(
              mapController: _map,
              options: const MapOptions(
                initialCenter: _baku,
                initialZoom: 13,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'az.macavela.app',
                ),
                MarkerLayer(
                  markers: [
                    if (_myPosition != null)
                      Marker(
                        point: _myPosition!,
                        width: 26,
                        height: 26,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.blue,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                        ),
                      ),
                    for (final b in items)
                      Marker(
                        point: LatLng(b.latitude, b.longitude),
                        width: 42,
                        height: 42,
                        child: GestureDetector(
                          onTap: () => setState(() => _selected = b),
                          child: Container(
                            decoration: BoxDecoration(
                              color: _color(b.category),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 4)
                              ],
                            ),
                            child: Icon(_icon(b.category),
                                color: Colors.white, size: 20),
                          ),
                        ),
                      ),
                  ],
                ),
                const SimpleAttributionWidget(
                  source: Text('OpenStreetMap contributors'),
                ),
              ],
            ),

            Positioned(
              top: 8,
              left: 12,
              right: 12,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Material(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(14),
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Obyekt axtar',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _search.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() {});
                                  },
                                ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Theme.of(context).cardColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 38,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final cat in const [
                            ['all', 'Hamısı'],
                            ['restaurant', 'Restoran'],
                            ['shop', 'Mağaza'],
                            ['souvenir', 'Suvenir'],
                            ['transport', 'Nəqliyyat'],
                            ['other', 'Digər'],
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(cat[1]),
                                selected: _category == cat[0],
                                onSelected: (_) =>
                                    setState(() => _category = cat[0]),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (widget.readOnly)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3BF),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Hesabınız təsdiq gözləyir. Xəritəyə baxa bilərsiniz, '
                          'lakin alış qeydə ala bilməzsiniz.',
                          style: TextStyle(color: Color(0xFF664D03)),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (snap.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator()),
            if (snap.hasError)
              Center(
                child: Card(
                  margin: const EdgeInsets.all(24),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(Api.errorText(snap.error!),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                            onPressed: _reload,
                            child: const Text('Yenidən')),
                      ],
                    ),
                  ),
                ),
              ),
            if (snap.hasData && items.isEmpty)
              Align(
                alignment: const Alignment(0, 0.55),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(_all.isEmpty
                        ? 'Hələ aktiv obyekt yoxdur.'
                        : 'Axtarışa uyğun obyekt tapılmadı.'),
                  ),
                ),
              ),

            Positioned(
              right: 14,
              bottom: _selected == null ? 70 : 210,
              child: FloatingActionButton.small(
                heroTag: 'locate',
                onPressed: _locate,
                child: const Icon(Icons.my_location),
              ),
            ),

            if (_selected != null)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: SafeArea(
                  top: false,
                  child: _SelectedCard(
                    biz: _selected!,
                    onClose: () => setState(() => _selected = null),
                    onDetails: () => _openDetails(_selected!),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _openDetails(Biz biz) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _BizSheet(biz: biz, readOnly: widget.readOnly),
    );
  }
}

class _SelectedCard extends StatelessWidget {
  const _SelectedCard({
    required this.biz,
    required this.onClose,
    required this.onDetails,
  });

  final Biz biz;
  final VoidCallback onClose;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(biz.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            Text('${biz.categoryLabel} · ${biz.address}',
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.percent, size: 16),
                const SizedBox(width: 6),
                Text(biz.commissionLabel),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: onDetails,
                child: const Text('Ətraflı'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BizSheet extends StatefulWidget {
  const _BizSheet({required this.biz, required this.readOnly});

  final Biz biz;
  final bool readOnly;

  @override
  State<_BizSheet> createState() => _BizSheetState();
}

class _BizSheetState extends State<_BizSheet> {
  bool _showForm = false;

  @override
  Widget build(BuildContext context) {
    final biz = widget.biz;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (biz.photoUrl.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  biz.photoUrl,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            if (biz.photoUrl.isNotEmpty) const SizedBox(height: 14),
            Text(biz.name,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(biz.categoryLabel,
                style: TextStyle(color: Theme.of(context).hintColor)),
            const SizedBox(height: 16),
            if (biz.address.isNotEmpty)
              _InfoRow(icon: Icons.place_outlined, text: biz.address),
            if (biz.workingHours.isNotEmpty)
              _InfoRow(
                  icon: Icons.schedule_outlined, text: biz.workingHours),
            if (biz.phone.isNotEmpty)
              _InfoRow(icon: Icons.phone_outlined, text: biz.phone),
            _InfoRow(icon: Icons.percent, text: biz.commissionLabel),
            if (biz.description.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(biz.description),
            ],
            const SizedBox(height: 22),
            if (!_showForm)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.readOnly
                      ? null
                      : () => setState(() => _showForm = true),
                  icon: const Icon(Icons.add_shopping_cart),
                  label: Text(widget.readOnly
                      ? 'Hesab təsdiqlənməyib'
                      : 'Alış qeydə al'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
              )
            else
              _PurchaseForm(biz: biz),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _PurchaseForm extends StatefulWidget {
  const _PurchaseForm({required this.biz});

  final Biz biz;

  @override
  State<_PurchaseForm> createState() => _PurchaseFormState();
}

class _PurchaseFormState extends State<_PurchaseForm> {
  final _amount = TextEditingController();
  final _receipt = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _receipt.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      _toast('Məbləği düzgün yazın.');
      return;
    }
    if (_receipt.text.trim().isEmpty) {
      _toast('Qəbz nömrəsini yazın.');
      return;
    }
    setState(() => _busy = true);
    try {
      await Api.createTransaction(
        business: widget.biz,
        amount: amount,
        receiptRef: _receipt.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Alış sorğusu göndərildi. Təsdiq gözləyir.'),
      ));
    } catch (e) {
      _toast(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Alış məbləği (AZN)',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            hintText: '100.00',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.payments_outlined),
          ),
        ),
        const SizedBox(height: 12),
        Text('Qəbz nömrəsi',
            style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        TextField(
          controller: _receipt,
          decoration: const InputDecoration(
            hintText: 'Məs. 0012345',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.receipt_outlined),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Komissiya serverdə hesablanır və obyekt təsdiqindən sonra balansınıza düşür.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Göndər'),
          ),
        ),
      ],
    );
  }
}
