import 'package:flutter/material.dart';

import '../../core/logout_confirm.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../notifications/notifications_screen.dart';
import 'guide_id_screen.dart';
import 'settings_screen.dart';
import 'terms_screen.dart';

class GuideProfileScreen extends StatelessWidget {
  const GuideProfileScreen({
    super.key,
    required this.me,
    required this.onRefreshMe,
  });

  final GuideInfo me;
  final Future<void> Function() onRefreshMe;

  Color _verificationColor() {
    switch (me.verification) {
      case 'verified':
        return const Color(0xFF2F9E44);
      case 'rejected':
        return const Color(0xFFC92A2A);
      default:
        return const Color(0xFFE8590C);
    }
  }

  Future<void> _edit(BuildContext context) async {
    final name = TextEditingController(text: me.fullName);
    final phone = TextEditingController(text: me.phone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Məlumatları redaktə et'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Ad, soyad',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefon',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ləğv et'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Saxla'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    if (name.text.trim().length < 3) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Adınızı yazın.')),
      );
      return;
    }
    try {
      await Api.updateProfile(fullName: name.text, phone: phone.text);
      await onRefreshMe();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Məlumatlar yeniləndi.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            onPressed: () => onRefreshMe(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: theme.colorScheme.primary,
              child: Text(
                me.fullName.isEmpty
                    ? '?'
                    : me.fullName.trim().substring(0, 1).toUpperCase(),
                style: const TextStyle(
                    fontSize: 30,
                    color: Colors.white,
                    fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              me.fullName.isEmpty ? 'Ad yoxdur' : me.fullName,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _verificationColor().withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                me.verificationLabel,
                style: TextStyle(
                    color: _verificationColor(),
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 26),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Bələdçi kodu'),
                  subtitle: Text(me.guideCode.isEmpty
                      ? 'Hələ təyin olunmayıb'
                      : me.guideCode),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: const Text('Telefon'),
                  subtitle: Text(me.phone.isEmpty ? '—' : me.phone),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: const Text('E-poçt'),
                  subtitle: Text(me.email.isEmpty ? '—' : me.email),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Məlumatları redaktə et'),
                  subtitle: const Text('Ad, soyad və telefon'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _edit(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: const Text('Bələdçi vəsiqəsi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => GuideIdScreen(me: me),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Bildirişlər'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Ayarlar'),
                  subtitle:
                      const Text('Dil, görünüş, bildirişlər və şərtlər'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('İstifadə şərtləri'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TermsScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (!me.verified)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3BF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Hesabınız təsdiq gözləyir. Təsdiqdən sonra alış qeydə ala '
                'biləcəksiniz.',
                style: TextStyle(color: Color(0xFF664D03)),
              ),
            ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => logoutWithConfirm(context),
            icon: const Icon(Icons.logout),
            label: const Text('Çıxış'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}
