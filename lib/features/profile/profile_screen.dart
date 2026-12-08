import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../data/guide_profile.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';

/// Profil və hesab sorğuları.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.me,
    required this.isAdmin,
    required this.onRefreshMe,
  });

  final GuideInfo me;
  final bool isAdmin;
  final Future<void> Function() onRefreshMe;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  GuideInfo get _me => GuideProfile.current ?? widget.me;

  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _editing = false;
  bool _saving = false;
  String? _msg;

  // Hesab sorğuları (yalnız admin)
  List<Map<String, dynamic>> _payouts = const [];
  bool _loadingPayouts = false;

  @override
  void initState() {
    super.initState();
    _name.text = _me.fullName;
    _phone.text = _me.phone;
    if (widget.isAdmin) _loadPayouts();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.me != widget.me) {
      _name.text = _me.fullName;
      _phone.text = _me.phone;
    }
  }

  Future<void> _loadPayouts() async {
    setState(() => _loadingPayouts = true);
    try {
      final rows = await Api.payouts();
      if (mounted) setState(() => _payouts = rows);
    } catch (_) {
      if (mounted) setState(() => _payouts = const []);
    } finally {
      if (mounted) setState(() => _loadingPayouts = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() {
      _saving = true;
      _msg = null;
    });
    try {
      await Api.updateProfile(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
      );
      await widget.onRefreshMe();
      if (mounted) setState(() => _msg = 'Profil yeniləndi.');
    } catch (e) {
      if (mounted) setState(() => _msg = Api.errorText(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('profile.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 36,
                    child: Text(
                      me.fullName.isEmpty ? '?' : me.fullName[0].toUpperCase(),
                      style: const TextStyle(fontSize: 28),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(me.fullName.isEmpty ? 'Naməlum' : me.fullName,
                      style: Theme.of(context).textTheme.titleLarge),
                  Text(me.email, style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Chip(
                    label: Text(
                      me.role == 'admin' || me.role == 'super_admin'
                          ? 'Administrator'
                          : me.role == 'guide'
                              ? 'Bələdçi'
                              : me.role,
                    ),
                  ),
                  if (me.role == 'guide') ...[
                    const SizedBox(height: 6),
                    Chip(
                      label: Text(me.verificationLabel),
                      backgroundColor: me.verified
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('Profil',
                          style: Theme.of(context).textTheme.titleMedium),
                      const Spacer(),
                      IconButton(
                        icon: Icon(_editing ? Icons.close : Icons.edit),
                        onPressed: () => setState(() => _editing = !_editing),
                      ),
                    ],
                  ),
                  if (_editing) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(
                        labelText: 'Ad və soyad',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefon',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _saving ? null : _saveProfile,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Yadda saxla'),
                    ),
                  ] else ...[
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: const Text('Ad'),
                      subtitle: Text(me.fullName),
                    ),
                    ListTile(
                      leading: const Icon(Icons.phone),
                      title: const Text('Telefon'),
                      subtitle: Text(me.phone.isEmpty ? '—' : me.phone),
                    ),
                  ],
                  if (_msg != null) ...[
                    const SizedBox(height: 6),
                    Text(_msg!, style: TextStyle(color: scheme.primary)),
                  ],
                ],
              ),
            ),
          ),
          if (widget.isAdmin) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hesab sorğuları',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (Api.user == null) ...[
                      Text(
                        'Hesab sorğuları yalnız server admin istifadəçisi ilə işləyir. '
                        'Supabase-də admin@macavela.az / admin456 istifadəçisini yaradın.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ] else if (_loadingPayouts) ...[
                      const Center(child: CircularProgressIndicator()),
                    ] else if (_payouts.isEmpty) ...[
                      Text('Hesab sorğusu yoxdur.',
                          style: Theme.of(context).textTheme.bodySmall),
                    ] else ...[
                      for (final p in _payouts)
                        ListTile(
                          title: Text('${p['amount']} AZN'),
                          subtitle: Text('${p['status']} • ${p['created_at'] ?? ''}'),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await Api.signOut();
              await ApiClient.instance.logout();
            },
            icon: const Icon(Icons.logout),
            label: Text(context.tr('profile.logout')),
          ),
        ],
      ),
    );
  }
}
