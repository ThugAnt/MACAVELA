import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../data/admin_api.dart';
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
