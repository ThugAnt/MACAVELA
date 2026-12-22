import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../core/logout_confirm.dart';
import '../../core/map_pin_size.dart';
import '../../core/ui_kit.dart';
import '../../data/notifications_api.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import 'terms_screen.dart';

String _pinSizeHint(BuildContext context, int percent) {
  final amount = '${percent.abs()}';
  if (percent == 0) {
    return context.tr('settings.pinSizeSame');
  }
  if (percent > 0) {
    return context.tr('settings.pinSizeBigger', {'amount': amount});
  }
  return context.tr('settings.pinSizeSmaller', {'amount': amount});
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          if (isBusinessOwner) _StorePermissionCard(ownerName: ownerName),
          LuxuryCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                LuxuryRow(
                  icon: Icons.translate,
                  title: context.tr('settings.language'),
                  subtitle:
                      '${context.appLanguage.label} (${context.appLanguage.code})',
                  onTap: () => _chooseLanguage(context),
                ),
                const Divider(height: 1, indent: 52),
                ValueListenableBuilder<ThemeMode>(
                  valueListenable: settings.themeMode,
                  builder: (context, mode, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LuxuryRow(
                        icon: mode == ThemeMode.light
                            ? Icons.light_mode_outlined
                            : mode == ThemeMode.dark
                                ? Icons.dark_mode_outlined
                                : Icons.brightness_auto_outlined,
                        title: context.tr('settings.appearance'),
                        subtitle: context.tr('settings.appearanceHint'),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: SizedBox(
                          width: double.infinity,
                          child: SegmentedButton<ThemeMode>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                label: Text(context.tr('settings.themeLight')),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                label: Text(context.tr('settings.themeDark')),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.system,
                                label: Text(context.tr('settings.themeSystem')),
                              ),
                            ],
                            selected: <ThemeMode>{mode},
                            onSelectionChanged: (value) =>
                                settings.themeMode.value = value.first,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, indent: 52),
                ValueListenableBuilder<bool>(
                  valueListenable: settings.notifications,
                  builder: (context, enabled, _) => LuxuryRow(
                    icon: Icons.notifications_outlined,
                    title: context.tr('settings.notifications'),
                    subtitle: context.tr(
                      enabled
                          ? 'settings.notificationsOn'
                          : 'settings.notificationsOff',
                    ),
                    trailing: Switch(
                      value: enabled,
                      onChanged: (on) => settings.notifications.value = on,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<double>(
            valueListenable: MapPinSize.instance.scale,
            builder: (context, _, __) {
              final percent = MapPinSize.instance.percent;
              return LuxuryCard(
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 8),
                child: Column(
                  children: [
                    LuxuryRow(
                      icon: Icons.place_outlined,
                      title: context.tr('settings.pinSize'),
                      subtitle: _pinSizeHint(context, percent),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '-100%',
                            style: TextStyle(
                              fontSize: 11,
                              color: LuxuryColors.muted,
                            ),
                          ),
                          Text(
                            '0%',
                            style: TextStyle(
                              fontSize: 11,
                              color: LuxuryColors.muted,
                            ),
                          ),
                          Text(
                            '+100%',
                            style: TextStyle(
                              fontSize: 11,
                              color: LuxuryColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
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
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          LuxuryCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                LuxuryRow(
                  icon: Icons.description_outlined,
                  title: context.tr('settings.terms'),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const TermsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 52),
                LuxuryRow(
                  icon: Icons.info_outline,
                  iconColor: LuxuryColors.muted,
                  title: context.tr('settings.about'),
                  subtitle: context.tr('profile.version', {'version': '0.1.0'}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _AdminAppealCard(ownerName: ownerName),
          if (isBusinessOwner) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: () => logoutWithConfirm(context),
              icon: const Icon(Icons.logout, size: 18),
              label: Text(context.tr('profile.logout')),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                foregroundColor: LuxuryColors.danger,
                side: BorderSide(
                  color: LuxuryColors.danger.withValues(alpha: 0.35),
                ),
              ),
            ),
          ],
        ],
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

    return LuxuryCard(
      margin: const EdgeInsets.only(bottom: 12),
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
                    Expanded(
                      child: Text(
                        context.tr('settings.storePermission'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('common.refresh'),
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
            );
          },
        ),
    );
  }
}
