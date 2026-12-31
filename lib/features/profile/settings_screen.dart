import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../core/confirm_dialog.dart';
import '../../core/logout_confirm.dart';
import '../../core/ui_kit.dart';
import '../../core/map_pin_size.dart';
import '../../data/notifications_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import 'terms_screen.dart';

String _pinSizeTitle(AppLanguage language) => switch (language) {
      AppLanguage.az => 'Mağaza stikerlərinin ölçüsü',
      AppLanguage.en => 'Store sticker size',
      AppLanguage.ru => 'Размер стикеров магазинов',
    };

String _pinSizeHint(BuildContext context, AppLanguage language, int percent) {
  final amount = percent.abs();
  if (percent == 0) {
    return context.tr('settings.pinSizeSame');
  }
  if (percent > 0) {
    return context.tr('settings.pinSizeBigger', {'amount': '$amount'});
  }
  return context.tr('settings.pinSizeSmaller', {'amount': '$amount'});
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.isBusinessOwner = false,
    this.ownerName = '',
    this.canDeleteAccount = true,
  });

  /// Mağaza sahibinə ikinci mağaza üçün müraciət bölməsi göstərilir.
  final bool isBusinessOwner;
  final String ownerName;

  /// Admin hesabında «Hesabımı sil» göstərilmir.
  final bool canDeleteAccount;

  /// İstifadəçi öz hesabını birdəfəlik silir (Google Play tələbi).
  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hesabı silmək istədiyinizdən əminsiniz?',
      message:
          'Hesab və bütün məlumatlar (profil, bələdçi kodu, mağaza '
          'bağlantıları, bildirişlər) birdəfəlik silinəcək. Bu əməliyyat geri '
          'qaytarıla bilməz.',
      cancelLabel: 'Qal',
      confirmLabel: 'Sil',
      destructive: true,
    );
    if (!ok) return;
    try {
      await Api.deleteMyAccount();
      await ApiClient.instance.logout();
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    }
  }

  Future<void> _chooseLanguage(BuildContext context) async {
    final settings = AppSettings.instance;
    final selected = await showDialog<AppLanguage>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(dialogContext.tr('settings.language')),
        children: [
          for (final language in AppLanguage.values)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(language),
              child: Row(
                children: [
                  Icon(
                    settings.language.value == language
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(language.label),
                  const Spacer(),
                  Text(
                    language.code,
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (selected != null) settings.language.value = selected;
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settings.title'))),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (isBusinessOwner) _StorePermissionCard(ownerName: ownerName),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    leading: const AppIconBadge(icon: Icons.translate_rounded),
                    title: Text(context.tr('settings.language')),
                    subtitle: Text(
                      '${context.appLanguage.label} (${context.appLanguage.code})',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _chooseLanguage(context),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ValueListenableBuilder<ThemeMode>(
                    valueListenable: settings.themeMode,
                    builder: (context, mode, _) => SwitchListTile(
                      secondary: const AppIconBadge(
                        icon: Icons.dark_mode_outlined,
                      ),
                      title: Text(context.tr('settings.dark')),
                      subtitle: Text(context.tr('settings.darkHint')),
                      value: mode == ThemeMode.dark,
                      onChanged: (on) => settings.themeMode.value =
                          on ? ThemeMode.dark : ThemeMode.light,
                    ),
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ValueListenableBuilder<bool>(
                    valueListenable: settings.notifications,
                    builder: (context, enabled, _) => SwitchListTile(
                      secondary: const AppIconBadge(
                        icon: Icons.notifications_outlined,
                      ),
                      title: Text(context.tr('settings.notifications')),
                      subtitle: Text(
                        context.tr(
                          enabled
                              ? 'settings.notificationsOn'
                              : 'settings.notificationsOff',
                        ),
                      ),
                      value: enabled,
                      onChanged: (on) => settings.notifications.value = on,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: MapPinSize.instance.scale,
                    builder: (context, _, __) {
                      final percent = MapPinSize.instance.percent;
                      return Column(
                        children: [
                          ListTile(
                            leading: const AppIconBadge(
                              icon: Icons.place_outlined,
                            ),
                            title: Text(_pinSizeTitle(context.appLanguage)),
                            subtitle: Text(
                              _pinSizeHint(context, context.appLanguage, percent),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('-100%', style: TextStyle(fontSize: 11)),
                                Text('0%', style: TextStyle(fontSize: 11)),
                                Text('+100%', style: TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Slider(
                              value: percent.toDouble(),
                              min: -100,
                              max: 100,
                              divisions: 8,
                              label: '${percent > 0 ? '+' : ''}$percent%',
                              onChanged: (value) =>
                                  MapPinSize.instance.percent = value.round(),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const AppIconBadge(
                      icon: Icons.description_outlined,
                    ),
                    title: Text(context.tr('settings.terms')),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TermsScreen(),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  const Divider(height: 1, indent: 16, endIndent: 16),
                  ListTile(
                    leading: const AppIconBadge(
                      icon: Icons.info_outline_rounded,
                    ),
                    title: Text(context.tr('settings.about')),
                    subtitle: Text(
                      context.tr('profile.version', {'version': '0.3.0'}),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _AdminAppealCard(ownerName: ownerName),
            if (canDeleteAccount) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: () => _deleteAccount(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  foregroundColor: const Color(0xFFC92A2A),
                ),
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Hesabımı sil'),
              ),
            ],
            if (isBusinessOwner) ...[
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
          ],
        ),
      ),
    );
  }
}

/// Bələdçi və mağaza sahibi adminə müraciət yazır.
class _AdminAppealCard extends StatefulWidget {
  const _AdminAppealCard({required this.ownerName});

  final String ownerName;

  @override
  State<_AdminAppealCard> createState() => _AdminAppealCardState();
}

class _AdminAppealCardState extends State<_AdminAppealCard> {
  final TextEditingController _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      _snack(context.tr('appeal.empty'));
      return;
    }
    setState(() => _busy = true);
    try {
      await AdminAppealsApi.send(
        fullName: widget.ownerName,
        message: text,
      );
      if (!mounted) return;
      _controller.clear();
      _snack(context.tr('appeal.sent'));
    } catch (e) {
      if (!mounted) return;
      _snack(Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LuxuryCard(
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconBadge(icon: Icons.support_agent_outlined, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('appeal.title'),
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('appeal.hint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: context.tr('appeal.field'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(
                        height: 16,
                        width: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined, size: 18),
                label: Text(context.tr('common.send')),
              ),
            ),
          ],
        ),
    );
  }
}

class _StorePermissionData {
  const _StorePermissionData({
    required this.stores,
    required this.requests,
    required this.slots,
  });

  final List<Biz> stores;
  final List<Map<String, dynamic>> requests;
  final int slots;

  bool get pending => requests.any((r) => r['status'] == 'pending');
  bool get hasFreeSlot => stores.length < slots;
}

/// Mağaza sahibi üçün ikinci mağaza icazəsi.
class _StorePermissionCard extends StatefulWidget {
  const _StorePermissionCard({required this.ownerName});

  final String ownerName;

  @override
  State<_StorePermissionCard> createState() => _StorePermissionCardState();
}

class _StorePermissionCardState extends State<_StorePermissionCard> {
  late Future<_StorePermissionData> _future = _load();
  bool _busy = false;

  Future<_StorePermissionData> _load() async {
    final stores = await Api.myBusinesses();
    final requests = await Api.myStoreRequests();
    final slots = await Api.storeSlots();
    return _StorePermissionData(
      stores: stores,
      requests: requests,
      slots: slots,
    );
  }

  void _reload() {
    setState(() => _future = _load());
  }

  Future<void> _request() async {
    setState(() => _busy = true);
    try {
      await Api.requestSecondStore(fullName: widget.ownerName);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('settings.requestSent'))),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GlassCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: FutureBuilder<_StorePermissionData>(
        future: _future,
        builder: (context, snap) {
          final data = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: const AppIconBadge(icon: Icons.storefront_outlined),
                title: Text(context.tr('settings.storePermission')),
                trailing: IconButton(
                  tooltip: context.tr('common.refresh'),
                  onPressed: _reload,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (snap.connectionState == ConnectionState.waiting)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (snap.hasError)
                      Text(
                        Api.errorText(snap.error!),
                        style: TextStyle(color: scheme.error),
                      )
                    else if (data != null) ...[
                      Text(
                        context.tr('settings.storeCount', {
                          'count': '${data.stores.length}',
                          'slots': '${data.slots}',
                        }),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.tr('settings.storeRule'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      if (data.pending)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(context.tr('settings.storePending')),
                        )
                      else if (data.hasFreeSlot)
                        Text(
                          context.tr(data.stores.isEmpty
                              ? 'settings.storeFirst'
                              : 'settings.storeAllowed'),
                          style: TextStyle(color: scheme.primary),
                        )
                      else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _request,
                            icon: _busy
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.send_outlined, size: 18),
                            label: Text(context.tr('settings.storeAsk')),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
