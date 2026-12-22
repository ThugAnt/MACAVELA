import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/logout_confirm.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../notifications/notifications_screen.dart';
import 'guide_id_screen.dart';
import 'settings_screen.dart';
import 'terms_screen.dart';
import '../../core/app_theme.dart';
import '../../core/ui_kit.dart';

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
        return LuxuryColors.success;
      case 'rejected':
        return LuxuryColors.danger;
      default:
        return LuxuryColors.warning;
    }
  }

  Future<void> _edit(BuildContext context) async {
    final name = TextEditingController(text: me.fullName);
    final phone = TextEditingController(text: me.phone);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('profile.edit')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: context.tr('auth.fullName'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.tr('auth.phone'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('common.save')),
          ),
        ],
      ),
    );
    if (saved != true) return;
    if (name.text.trim().length < 3) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('profile.nameRequired'))),
      );
      return;
    }
    try {
      await Api.updateProfile(fullName: name.text, phone: phone.text);
      await onRefreshMe();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('profile.saved'))),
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
        title: Text(context.tr('nav.profile')),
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
              me.fullName.isEmpty
                  ? context.tr('profile.noName')
                  : me.fullName,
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
          LuxuryCard(padding: EdgeInsets.zero, 
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(context.tr('profile.guideCode')),
                  subtitle: Text(me.guideCode.isEmpty
                      ? context.tr('profile.codeNotSet')
                      : me.guideCode),
                ),
                const Divider(height: 1),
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
          LuxuryCard(padding: EdgeInsets.zero, 
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(context.tr('profile.edit')),
                  subtitle: Text(context.tr('profile.editHint')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _edit(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.badge_outlined),
                  title: Text(context.tr('profile.guideId')),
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
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(context.tr('settings.terms')),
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
              child: Text(
                context.tr('profile.pendingNote'),
                style: const TextStyle(color: Color(0xFF664D03)),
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
