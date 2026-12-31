import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/admin_api.dart';
import '../../data/admin_ops_api.dart';
import '../../data/supabase_api.dart';
import '../map/add_store_screen.dart';
import '../profile/manage_stores_screen.dart';

/// Admin obyekt idarəetməsi: axtarış, yeni obyekt, redaktə, sahib, məhsullar.
class AdminBusinessesScreen extends StatefulWidget {
  const AdminBusinessesScreen({super.key});

  @override
  State<AdminBusinessesScreen> createState() => _AdminBusinessesScreenState();
}

class _AdminBusinessesScreenState extends State<AdminBusinessesScreen> {
  late Future<List<AdminBusiness>> _future = AdminApi.businesses();
  final _search = TextEditingController();
  String _status = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _future = AdminApi.businesses());

  /// Yeni obyekt köhnə sistemlə: xəritədə yerləşdirmə, stiker və məhsullarla.
  Future<void> _newBusiness() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddStoreScreen(
          initialCenter: LatLng(40.4093, 49.8671),
        ),
      ),
    );
    if (added == true) _reload();
  }

  Future<void> _edit(AdminBusiness store) async {
    final owners = (await AdminApi.users())
        .where((u) => u.role == 'business' || u.role == 'guide')
        .toList();
    if (!mounted) return;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _BusinessDialog(store: store, owners: owners),
    );
    if (changed == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Obyektlər'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
          IconButton(
            tooltip: 'Yeni obyekt',
            onPressed: _newBusiness,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Ad, ünvan və ya kateqoriya üzrə axtar',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final e in const [
                  ['', 'Hamısı'],
                  ['active', 'Aktiv'],
                  ['pending', 'Gözləmədə'],
                  ['disabled', 'Deaktiv'],
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(e[1]),
                      selected: _status == e[0],
                      onSelected: (_) => setState(() => _status = e[0]),
                    ),
                  ),
              ],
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
                  return Center(child: Text(Api.errorText(snap.error!)));
                }
                final q = _search.text.trim().toLowerCase();
                final list = (snap.data ?? const <AdminBusiness>[]).where((b) {
                  if (_status.isNotEmpty && b.status != _status) return false;
                  if (q.isEmpty) return true;
                  return b.name.toLowerCase().contains(q) ||
                      b.address.toLowerCase().contains(q) ||
                      b.category.toLowerCase().contains(q);
                }).toList();
                if (list.isEmpty) {
                  return const Center(child: Text('Obyekt tapılmadı.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final b = list[i];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.storefront_outlined),
                        title: Text(b.name),
                        subtitle: Text(
                          '${b.address}\n${b.statusLabel} · ${b.products.length} məhsul'
                          '${b.workingHours.isEmpty ? '' : ' · ${b.workingHours}'}',
                        ),
                        isThreeLine: true,
                        trailing: IconButton(
                          tooltip: 'Redaktə et',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _edit(b),
                        ),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  ManageStoreDetailScreen(store: b),
                            ),
                          );
                          _reload();
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _newBusiness,
        icon: const Icon(Icons.add),
        label: const Text('Yeni obyekt'),
      ),
    );
  }
}

class _BusinessDialog extends StatefulWidget {
  const _BusinessDialog({this.store, required this.owners});

  final AdminBusiness? store;
  final List<ManagedUser> owners;

  @override
  State<_BusinessDialog> createState() => _BusinessDialogState();
}

class _BusinessDialogState extends State<_BusinessDialog> {
  late final _name = TextEditingController(text: widget.store?.name ?? '');
  late final _address =
      TextEditingController(text: widget.store?.address ?? '');
  late final _desc =
      TextEditingController(text: widget.store?.description ?? '');
  late final _hours =
      TextEditingController(text: widget.store?.workingHours ?? '');
  late final _phone = TextEditingController(text: widget.store?.phone ?? '');
  late final _lat = TextEditingController(
      text: widget.store == null || widget.store!.latitude == 0
          ? '40.4093'
          : widget.store!.latitude.toString());
  late final _lng = TextEditingController(
      text: widget.store == null || widget.store!.longitude == 0
          ? '49.8671'
          : widget.store!.longitude.toString());
  late String _category = _validCategory(widget.store?.displayCategory ?? 'other');
  late String _status = widget.store?.status ?? 'active';
  String? _ownerId;
  bool _busy = false;
  String? _error;

  static String _validCategory(String c) {
    const known = {
      'restaurant',
      'shop',
      'souvenir',
      'transport',
      'other',
    };
    return known.contains(c) ? c : 'other';
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _desc.dispose();
    _hours.dispose();
    _phone.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty || _address.text.trim().isEmpty) {
      setState(() => _error = 'Ad və ünvan məcburidir.');
      return;
    }
    final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
    if (lat == null || lng == null) {
      setState(() => _error = 'Koordinatlar düzgün deyil.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.store == null) {
        await AdminApi.createBusiness(
          name: _name.text,
          category: _category,
          address: _address.text,
          latitude: lat,
          longitude: lng,
          description: _desc.text,
          products: const [],
        );
        final list = await AdminApi.businesses();
        final created = list
            .where((b) => b.name.trim() == _name.text.trim())
            .toList();
        if (created.isNotEmpty) {
          final id = created.last.id;
          await AdminOpsApi.updateBusiness(
            businessId: id,
            name: _name.text,
            category: _category,
            address: _address.text,
            description: _desc.text,
            workingHours: _hours.text,
            phone: _phone.text,
            status: 'active',
          );
          if (_ownerId != null) {
            await AdminOpsApi.linkBusinessOwner(id, _ownerId!);
          }
        }
      } else {
        await AdminOpsApi.updateBusiness(
          businessId: widget.store!.id,
          name: _name.text,
          category: _category,
          address: _address.text,
          description: _desc.text,
          workingHours: _hours.text,
          phone: _phone.text,
          status: _status,
        );
        await AdminOpsApi.updateBusinessLocation(
          businessId: widget.store!.id,
          latitude: lat,
          longitude: lng,
        );
        if (_ownerId != null) {
          await AdminOpsApi.linkBusinessOwner(widget.store!.id, _ownerId!);
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = Api.errorText(e);
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.store == null;
    return AlertDialog(
      title: Text(isNew ? 'Yeni obyekt' : 'Obyekti redaktə et'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Ad',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(
                labelText: 'Kateqoriya',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'restaurant', child: Text('Restoran')),
                DropdownMenuItem(value: 'shop', child: Text('Mağaza')),
                DropdownMenuItem(value: 'souvenir', child: Text('Suvenir')),
                DropdownMenuItem(value: 'transport', child: Text('Nəqliyyat')),
                DropdownMenuItem(value: 'other', child: Text('Digər')),
              ],
              onChanged: (v) => setState(() => _category = v ?? 'other'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _address,
              decoration: const InputDecoration(
                labelText: 'Ünvan',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _lat,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Enlik',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _lng,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Uzunluq',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _hours,
              decoration: const InputDecoration(
                labelText: 'İş saatları',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefon',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _desc,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Təsvir',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'active', child: Text('Aktiv')),
                DropdownMenuItem(value: 'pending', child: Text('Gözləmədə')),
                DropdownMenuItem(value: 'paused', child: Text('Fasilədə')),
                DropdownMenuItem(value: 'disabled', child: Text('Deaktiv')),
              ],
              onChanged: (v) => setState(() => _status = v ?? 'active'),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _ownerId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Sahib (istəyə bağlı)',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final o in widget.owners)
                  DropdownMenuItem(
                    value: o.userId,
                    child: Text('${o.displayName} · ${o.role}',
                        overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() => _ownerId = v),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Ləğv et'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(isNew ? 'Yarat' : 'Saxla'),
        ),
      ],
    );
  }
}
