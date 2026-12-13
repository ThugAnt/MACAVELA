import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/map_pin_size.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import 'terms_screen.dart';

String _pinSizeTitle(AppLanguage language) => switch (language) {
      AppLanguage.az => 'Mağaza stikerlərinin ölçüsü',
      AppLanguage.en => 'Store sticker size',
      AppLanguage.ru => 'Размер стикеров магазинов',
    };

String _pinSizeHint(AppLanguage language, int percent) {
  final amount = percent.abs();
  if (percent == 0) {
    return switch (language) {
      AppLanguage.az => 'Mağaza stikerləri xəritənin öz ikonları ilə eynidir.',
      AppLanguage.en =>
        'Store stickers are the same size as the map’s own icons.',
      AppLanguage.ru =>
        'Стикеры магазинов такого же размера, как собственные иконки карты.',
    };
  }
  if (percent > 0) {
    return switch (language) {
      AppLanguage.az =>
        'Mağaza stikerləri xəritənin öz ikonlarından $amount% böyükdür.',
      AppLanguage.en =>
        'Store stickers are $amount% bigger than the map’s own icons.',
      AppLanguage.ru =>
        'Стикеры магазинов на $amount% больше собственных иконок карты.',
    };
  }
  return switch (language) {
    AppLanguage.az =>
      'Mağaza stikerləri xəritənin öz ikonlarından $amount% kiçikdir.',
    AppLanguage.en =>
      'Store stickers are $amount% smaller than the map’s own icons.',
    AppLanguage.ru =>
      'Стикеры магазинов на $amount% меньше собственных иконок карты.',
  };
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    this.isBusinessOwner = false,
    this.ownerName = '',
  });

  /// Mağaza sahibinə ikinci mağaza üçün müraciət bölməsi göstərilir.
  final bool isBusinessOwner;
  final String ownerName;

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
      body: ListView(
        children: [
          if (isBusinessOwner) _StorePermissionCard(ownerName: ownerName),
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(context.tr('settings.language')),
            subtitle: Text(
              '${context.appLanguage.label} (${context.appLanguage.code})',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _chooseLanguage(context),
          ),
          const Divider(),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: settings.themeMode,
            builder: (context, mode, _) => SwitchListTile(
              secondary: const Icon(Icons.dark_mode_outlined),
              title: Text(context.tr('settings.dark')),
              subtitle: Text(context.tr('settings.darkHint')),
              value: mode == ThemeMode.dark,
              onChanged: (on) => settings.themeMode.value =
                  on ? ThemeMode.dark : ThemeMode.light,
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: settings.notifications,
            builder: (context, enabled, _) => SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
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
          const Divider(),
          ValueListenableBuilder<double>(
            valueListenable: MapPinSize.instance.scale,
            builder: (context, _, __) {
              final percent = MapPinSize.instance.percent;
              return Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.place_outlined),
                    title: Text(_pinSizeTitle(context.appLanguage)),
                    subtitle: Text(
                      _pinSizeHint(context.appLanguage, percent),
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
          const Divider(),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: Text(context.tr('settings.terms')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TermsScreen(),
                ),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(context.tr('settings.about')),
            subtitle: Text(
              context.tr('profile.version', {'version': '0.1.0'}),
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
        const SnackBar(content: Text('Sorğu adminə göndərildi.')),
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

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: FutureBuilder<_StorePermissionData>(
          future: _future,
          builder: (context, snap) {
            final data = snap.data;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.storefront_outlined, color: scheme.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Mağaza icazəsi',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Yenilə',
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                if (snap.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snap.hasError)
                  Text(
                    Api.errorText(snap.error!),
                    style: TextStyle(color: scheme.error),
                  )
                else if (data != null) ...[
                  Text(
                    'Mağazalarınız: ${data.stores.length}. '
                    'İcazə verilən mağaza sayı: ${data.slots}.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hər mağaza sahibi 1 mağaza yarada bilər. İkinci '
                    'mağaza üçün adminə müraciət edin.',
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
                      child:
                          const Text('Sorğunuz admin tərəfindən yoxlanılır.'),
                    )
                  else if (data.hasFreeSlot)
                    Text(
                      data.stores.isEmpty
                          ? 'Əvvəlcə ilk mağazanızı yaradın.'
                          : 'İkinci mağaza üçün icazəniz var. Mağaza '
                              'panelindən yeni mağaza əlavə edin.',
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
                        label: const Text(
                          'İkinci mağaza üçün adminə müraciət et',
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
