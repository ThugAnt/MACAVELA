import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/api_client.dart';
import '../../core/app_settings.dart';
import '../../core/confirm_dialog.dart';
import '../../core/logout_confirm.dart';
import '../../core/ui_kit.dart';
import '../../core/money.dart';
import '../../core/ui_kit.dart';
import '../../data/admin_api.dart';
import '../../data/app_events.dart';
import '../../data/notifications_api.dart';
import '../../data/guide_profile.dart';
import '../../data/supabase_api.dart';
import '../../models/sb_models.dart';
import '../notifications/notifications_screen.dart';
import 'manage_stores_screen.dart';
import 'manage_users_screen.dart';
import 'phone_verify_screen.dart';
import 'settings_screen.dart';

/// Profil bölməsi: vəsiqə kartı, bildirişlər, ayarlar.
/// Admin üçün əlavə olaraq hesab sorğuları (qəbul / rədd) göstərilir.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.me,
    required this.isAdmin,
    required this.onRefreshMe,
  });

  final GuideInfo me;
  final bool isAdmin;
  final Future<void> Function() onRefreshMe;

  Future<void> _signOut(BuildContext context) async {
    await logoutWithConfirm(context);
  }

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

  /// +1 il uzatma sorğusunu adminə göndərir (müddət avtomatik uzadılmır).
  Future<void> _requestExtension(BuildContext context, GuideInfo me) async {
    final name = me.fullName.trim().isNotEmpty
        ? me.fullName.trim()
        : (me.email.isEmpty ? context.tr('common.user') : me.email);
    try {
      await Api.requestValidityExtension(fullName: name);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('profile.extensionSent', {'name': name}),
          ),
        ),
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
    final scheme = Theme.of(context).colorScheme;

    return AppBackground(
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: scheme.primaryContainer,
                  child: Icon(
                    isAdmin ? Icons.admin_panel_settings : Icons.person_outline,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(isAdmin ? 'profile.admin' : 'profile.guide'),
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        isAdmin
                            ? 'Server administrator hesabı'
                            : 'Server hesabı ilə daxil olunub',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _IdentityCard(
              me: me,
              onRequestExtension: () => _requestExtension(context, me),
            ),
            if (!me.phoneVerified) ...[
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: Icon(Icons.phone_iphone, color: scheme.primary),
                  title: const Text(
                    'Telefon təsdiqi',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Nömrə təsdiqlənməyib — SMS ilə təsdiqlə',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final changed = await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => PhoneVerifyScreen(me: me),
                      ),
                    );
                    if (changed == true) {
                      await onRefreshMe();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Telefon nömrəsi təsdiqləndi.'),
                          ),
                        );
                      }
                    }
                  },
                ),
              ),
            ],
            const SizedBox(height: 16),
            Card(
              child: AnimatedBuilder(
                animation: Listenable.merge(
                  [AppEvents.unread, NotificationsApi.unread],
                ),
                builder: (context, _) {
                  final unread =
                      AppEvents.unread.value + NotificationsApi.unread.value;
                  return ListTile(
                    leading: Icon(
                      Icons.notifications_outlined,
                      color: scheme.primary,
                    ),
                    title: Text(
                      context.tr('notifications.title'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      unread == 0
                          ? context.tr('notifications.emptyShort')
                          : context.tr('notifications.unread', {
                              'count': '$unread',
                            }),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (unread > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '$unread',
                              style: TextStyle(
                                color: scheme.onPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            Card(
              child: ListTile(
                leading: Icon(Icons.settings_outlined, color: scheme.primary),
                title: Text(
                  context.tr('profile.settings'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(context.tr('profile.settingsHint')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SettingsScreen(
                        isBusinessOwner: me.role == 'business',
                        ownerName: me.fullName,
                      ),
                    ),
                  );
                },
              ),
            ),
            if (isAdmin) ...[
              const SizedBox(height: 8),
              _AccountRequestsCard(onRefreshMe: onRefreshMe),
              const SizedBox(height: 8),
              const _StoreRequestsCard(),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading:
                      Icon(Icons.people_alt_outlined, color: scheme.primary),
                  title: const Text(
                    'İstifadəçiləri idarə et',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Hesabı dondur, hesabı sil, məlumatlara bax',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ManageUsersScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading:
                      Icon(Icons.storefront_outlined, color: scheme.primary),
                  title: const Text(
                    'Mağazaları idarə et',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Mağazanı dondur, mağazanı sil, məhsulları redaktə et',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ManageStoresScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              const _ExtensionRequestsCard(),
            ],
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('MACAVELA'),
              subtitle: Text(
                context.tr('profile.version', {'version': '0.1.0'}),
              ),
            ),
            if (!isAdmin) ...[
              const SizedBox(height: 8),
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
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () => _signOut(context),
              child: Text(context.tr('profile.logout')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Admin üçün hesab açma sorğuları: qəbul et / rədd et.
class _AccountRequestsCard extends StatefulWidget {
  const _AccountRequestsCard({required this.onRefreshMe});

  final Future<void> Function() onRefreshMe;

  @override
  State<_AccountRequestsCard> createState() => _AccountRequestsCardState();
}

class _AccountRequestsCardState extends State<_AccountRequestsCard> {
  late Future<List<AccountRequest>> _future = AdminApi.accountRequests();
  String? _busyUser;

  void _reload() {
    setState(() => _future = AdminApi.accountRequests());
  }

  Future<void> _decide(
    AccountRequest request,
    bool approved, {
    String role = 'guide',
  }) async {
    setState(() => _busyUser = request.userId);
    try {
      await AdminApi.setVerification(
        request.userId,
        approved: approved,
        role: role,
      );
      await widget.onRefreshMe();
      if (!mounted) return;
      final label = switch (role) {
        'business' => context.tr('role.business'),
        'admin' => context.tr('role.admin'),
        _ => context.tr('profile.guide'),
      };
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approved
                ? context.tr('admin.accountApproved', {'role': label})
                : context.tr('admin.accountRejected'),
          ),
        ),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busyUser = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LuxuryCard(padding: EdgeInsets.zero, 
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.verified_user_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('admin.accountRequests'),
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
            Text(
              context.tr('admin.accountRequestsHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (Supabase.instance.client.auth.currentSession == null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  context.tr('admin.accountRequestsLoginNeeded'),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ] else
              FutureBuilder<List<AccountRequest>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        Api.errorText(snap.error!),
                        style: TextStyle(color: scheme.error),
                      ),
                    );
                  }
                  final items = snap.data ?? const <AccountRequest>[];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(context.tr('admin.noAccountRequests')),
                    );
                  }
                  return Column(
                    children: [
                      for (final request in items)
                        _RequestTile(
                          request: request,
                          busy: _busyUser == request.userId,
                          onApproveRole: (role) =>
                              _decide(request, true, role: role),
                          onReject: () => _decide(request, false),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({
    required this.request,
    required this.busy,
    required this.onApproveRole,
    required this.onReject,
  });

  final AccountRequest request;
  final bool busy;
  final ValueChanged<String> onApproveRole;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      context.tr('admin.regRole',
                          {'role': request.roleLabel}),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (request.phone.isNotEmpty)
                      Text(
                        request.phone,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (request.email.isNotEmpty)
                      Text(
                        request.email,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (request.rejected ? scheme.error : scheme.primary)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  request.statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: request.rejected ? scheme.error : scheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => onApproveRole('guide'),
                  icon: const Icon(Icons.travel_explore, size: 18),
                  label: Text(context.tr('admin.approveGuide')),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => onApproveRole('business'),
                  icon: const Icon(Icons.storefront_outlined, size: 18),
                  label: Text(context.tr('admin.approveBusiness')),
                ),
                FilledButton.tonalIcon(
                  onPressed: () => onApproveRole('admin'),
                  icon:
                      const Icon(Icons.admin_panel_settings_outlined, size: 18),
                  label: Text(context.tr('admin.approveAdmin')),
                ),
                OutlinedButton.icon(
                  onPressed: onReject,
                  icon: const Icon(Icons.close, size: 18),
                  label: Text(context.tr('common.reject')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Admin üçün mağaza sahiblərinin ikinci mağaza sorğuları.
class _StoreRequestsCard extends StatefulWidget {
  const _StoreRequestsCard();

  @override
  State<_StoreRequestsCard> createState() => _StoreRequestsCardState();
}

class _StoreRequestsCardState extends State<_StoreRequestsCard> {
  late Future<List<StoreRequest>> _future = AdminApi.storeRequests();
  String? _busyId;

  void _reload() {
    setState(() => _future = AdminApi.storeRequests());
  }

  Future<void> _decide(StoreRequest request, bool approved) async {
    setState(() => _busyId = request.id);
    try {
      await AdminApi.decideStoreRequest(request, approved: approved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(approved
                ? 'admin.storeApproved'
                : 'admin.storeRejected'),
          ),
        ),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LuxuryCard(padding: EdgeInsets.zero, 
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.add_business_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('admin.storeRequests'),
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
            Text(
              context.tr('admin.storeRequestsHint'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (Supabase.instance.client.auth.currentSession == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  context.tr('admin.storeRequestsLoginNeeded'),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              FutureBuilder<List<StoreRequest>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        Api.errorText(snap.error!),
                        style: TextStyle(color: scheme.error),
                      ),
                    );
                  }
                  final items = snap.data ?? const <StoreRequest>[];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(context.tr('admin.noStoreRequests')),
                    );
                  }
                  return Column(
                    children: [
                      for (final request in items)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                request.message,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (request.note.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  request.note,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _busyId == request.id
                                          ? null
                                          : () => _decide(request, true),
                                      icon: const Icon(Icons.check, size: 18),
                                      label: Text(context.tr('common.approve')),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _busyId == request.id
                                          ? null
                                          : () => _decide(request, false),
                                      icon: const Icon(Icons.close, size: 18),
                                      label: Text(context.tr('common.reject')),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Şəxsiyyət vəsiqəsi formatında istifadəçi məlumatları.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.me, required this.onRequestExtension});

  final GuideInfo me;
  final VoidCallback onRequestExtension;

  @override
  Widget build(BuildContext context) {
    final gold = LuxuryPalette.dark.gold;
    final white = Colors.white.withValues(alpha: 0.92);
    final muted = Colors.white.withValues(alpha: 0.62);
    final verified = me.verified;
    final name = me.fullName.isEmpty ? me.email : me.fullName;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LuxuryRadii.xl),
        gradient: navyCardGradient,
        border: Border.all(
          color: LuxuryPalette.dark.gold.withValues(alpha: 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: LuxuryColors.shadow,
            blurRadius: 26,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, color: gold, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('profile.idCountry'),
                      style: TextStyle(
                        color: gold,
                        fontSize: 10,
                        letterSpacing: 1.3,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.tr('profile.idTitle'),
                      style: TextStyle(
                        color: white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 78,
                height: 98,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: me.avatarUrl.isEmpty
                    ? Icon(
                        Icons.person,
                        size: 52,
                        color: Colors.white.withValues(alpha: 0.55),
                      )
                    : Image.network(
                        me.avatarUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.person,
                          size: 52,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _CardLine(
                      label: context.tr('receipt.status'),
                      value: me.verificationLabel,
                      labelColor: muted,
                      valueColor: verified
                          ? LuxuryPalette.dark.success
                          : LuxuryPalette.dark.warning,
                    ),
                    _CardLine(
                      label: context.tr('profile.idNumber'),
                      value: me.guideCode.isEmpty ? '—' : me.guideCode,
                      labelColor: muted,
                      valueColor: white,
                    ),
                    _CardLine(
                      label: context.tr('profile.email'),
                      value: me.email.isEmpty ? '—' : me.email,
                      labelColor: muted,
                      valueColor: white,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Divider(color: Colors.white.withValues(alpha: 0.16), height: 26),
          _CardLine(
            label: context.tr('profile.phone'),
            value: me.phone.isEmpty ? '—' : me.phone,
            labelColor: muted,
            valueColor: white,
            suffix: me.phoneVerified && me.phone.isNotEmpty
                ? const Icon(
                    Icons.verified_rounded,
                    color: Color(0xFF69DB7C),
                    size: 16,
                  )
                : null,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.event_available, color: gold, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('profile.validity'),
                            style: TextStyle(color: muted, fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          ValueListenableBuilder<DateTime>(
                            valueListenable: GuideValidity.validUntil,
                            builder: (context, date, _) => Text(
                              formatDate(date),
                              style: TextStyle(
                                color: white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('profile.extendRequestNote'),
                  style: TextStyle(color: muted, fontSize: 12, height: 1.35),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: onRequestExtension,
                    style: TextButton.styleFrom(foregroundColor: gold),
                    icon: Icon(Icons.add, size: 18, color: gold),
                    label: Text(
                      context.tr('profile.extend'),
                      style: TextStyle(
                        color: gold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin üçün bələdçilik müddətinin +1 il uzadılması sorğuları.
class _ExtensionRequestsCard extends StatefulWidget {
  const _ExtensionRequestsCard();

  @override
  State<_ExtensionRequestsCard> createState() => _ExtensionRequestsCardState();
}

class _ExtensionRequestsCardState extends State<_ExtensionRequestsCard> {
  late Future<List<ExtensionRequest>> _future = AdminApi.extensionRequests();
  String? _busyId;

  void _reload() {
    setState(() => _future = AdminApi.extensionRequests());
  }

  Future<void> _decide(ExtensionRequest request, bool approved) async {
    setState(() => _busyId = request.id);
    try {
      await AdminApi.decideExtension(request, approved: approved);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr(approved
                ? 'admin.extensionApproved'
                : 'admin.extensionRejected'),
          ),
        ),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(Api.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return LuxuryCard(padding: EdgeInsets.zero, 
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.event_repeat, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.tr('admin.extensionRequests'),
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
            if (Supabase.instance.client.auth.currentSession == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  context.tr('admin.extensionRequestsLoginNeeded'),
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              )
            else
              FutureBuilder<List<ExtensionRequest>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        Api.errorText(snap.error!),
                        style: TextStyle(color: scheme.error),
                      ),
                    );
                  }
                  final items = snap.data ?? const <ExtensionRequest>[];
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(context.tr('admin.noExtensionRequests')),
                    );
                  }
                  return Column(
                    children: [
                      for (final request in items)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                request.message,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.icon(
                                      onPressed: _busyId == request.id
                                          ? null
                                          : () => _decide(request, true),
                                      icon: const Icon(Icons.check, size: 18),
                                      label: Text(context.tr('common.approve')),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _busyId == request.id
                                          ? null
                                          : () => _decide(request, false),
                                      icon: const Icon(Icons.close, size: 18),
                                      label: Text(context.tr('common.reject')),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _CardLine extends StatelessWidget {
  const _CardLine({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    this.suffix,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final Widget? suffix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: TextStyle(color: labelColor, fontSize: 11.5),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (suffix != null) ...[
                  const SizedBox(width: 6),
                  suffix!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
