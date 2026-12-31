import 'package:flutter/material.dart';

import '../../core/logout_confirm.dart';
import '../../core/ui_kit.dart';
import '../../models/sb_models.dart';
import '../notifications/notifications_screen.dart';
import '../profile/settings_screen.dart';

/// Mağaza sahibi üçün profil bölməsi: məlumatlar, bildirişlər, ayarlar.
class BusinessProfileScreen extends StatelessWidget {
  const BusinessProfileScreen({super.key, required this.me});

  final GuideInfo me;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav.profile'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: scheme.primary,
              backgroundImage: me.avatarUrl.isNotEmpty
                  ? NetworkImage(me.avatarUrl)
                  : null,
              child: me.avatarUrl.isNotEmpty
                  ? null
                  : Text(
                      me.fullName.isEmpty
                          ? '?'
                          : me.fullName.trim().substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        fontSize: 30,
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              me.fullName.isEmpty
                  ? context.tr('profile.noName')
                  : me.fullName,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                context.tr('role.business'),
                style: TextStyle(
                  color: scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          LuxuryCard(
            padding: EdgeInsets.zero,
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: Text(context.tr('auth.phone')),
                  subtitle: Text(me.phone.isEmpty ? '—' : me.phone),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.mail_outline),
                  title: Text(context.tr('profile.email')),
                  subtitle: Text(me.email.isEmpty ? '—' : me.email),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LuxuryCard(
            padding: EdgeInsets.zero,
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: Text(context.tr('notifications.title')),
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
                  title: Text(context.tr('settings.title')),
                  subtitle: Text(context.tr('profile.settingsHint')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SettingsScreen(
                        isBusinessOwner: true,
                        ownerName: me.fullName,
                        canDeleteAccount: true,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => logoutWithConfirm(context),
            icon: const Icon(Icons.logout),
            label: Text(context.tr('profile.logout')),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
          ),
        ],
      ),
    );
  }
}
