import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/app_theme.dart';
import '../../data/supabase_api.dart';

/// E-poçt + parol ilə giriş və qeydiyyat.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _fullName = TextEditingController();
  final _phone = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _register = false;
  String _role = 'guide';
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _fullName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    // Hər hesab Supabase serverindən yoxlanılır.
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      if (_register) {
        await Api.signUp(
          email: _email.text,
          password: _password.text,
          fullName: _fullName.text,
          phone: _phone.text,
          role: _role,
        );
        if (Api.session == null) {
          setState(() => _info = context.tr('auth.checkEmail'));
        }
      } else {
        await Api.signIn(_email.text, _password.text);
      }
    } catch (e) {
      setState(() => _error = Api.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleMode() {
    setState(() {
      _register = !_register;
      _error = null;
      _info = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 48).clamp(0.0, 900.0),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _header(context, theme),
                          const SizedBox(height: 28),
                          _panel(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                AnimatedSize(
                                  duration: LuxuryMotion.base,
                                  curve: LuxuryMotion.curve,
                                  alignment: Alignment.topCenter,
                                  child: _register
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            TextFormField(
                                              controller: _fullName,
                                              textInputAction:
                                                  TextInputAction.next,
                                              decoration: InputDecoration(
                                                labelText: context
                                                    .tr('auth.fullName'),
                                                prefixIcon: const Icon(
                                                  Icons.person_outline,
                                                ),
                                              ),
                                              validator: (v) =>
                                                  (v ?? '').trim().length < 3
                                                      ? context.tr(
                                                          'auth.nameRequired',
                                                        )
                                                      : null,
                                            ),
                                            const SizedBox(height: 14),
                                            TextFormField(
                                              controller: _phone,
                                              keyboardType: TextInputType.phone,
                                              textInputAction:
                                                  TextInputAction.next,
                                              decoration: InputDecoration(
                                                labelText:
                                                    context.tr('auth.phone'),
                                                prefixIcon: const Icon(
                                                  Icons.phone_outlined,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            Text(
                                              context.tr('auth.accountType'),
                                              style: theme
                                                  .textTheme.labelMedium,
                                            ),
                                            const SizedBox(height: 8),
                                            SegmentedButton<String>(
                                              showSelectedIcon: false,
                                              segments: [
                                                ButtonSegment<String>(
                                                  value: 'guide',
                                                  icon: const Icon(
                                                    Icons.travel_explore,
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    context
                                                        .tr('profile.guide'),
                                                  ),
                                                ),
                                                ButtonSegment<String>(
                                                  value: 'business',
                                                  icon: const Icon(
                                                    Icons.storefront_outlined,
                                                    size: 18,
                                                  ),
                                                  label: Text(
                                                    context.tr('role.business'),
                                                  ),
                                                ),
                                              ],
                                              selected: <String>{_role},
                                              onSelectionChanged: (value) =>
                                                  setState(
                                                    () => _role = value.first,
                                                  ),
                                            ),
                                            if (_role == 'business')
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 10,
                                                ),
                                                child: Text(
                                                  context.tr(
                                                    'auth.businessNote',
                                                  ),
                                                  style: theme
                                                      .textTheme.bodySmall,
                                                ),
                                              ),
                                            const SizedBox(height: 16),
                                          ],
                                        )
                                      : const SizedBox.shrink(),
                                ),
                                TextFormField(
                                  controller: _email,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: InputDecoration(
                                    labelText: context.tr('profile.email'),
                                    prefixIcon:
                                        const Icon(Icons.mail_outline),
                                  ),
                                  validator: (v) {
                                    final t = (v ?? '').trim();
                                    if (!t.contains('@') || !t.contains('.')) {
                                      return context.tr('auth.invalidEmail');
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _obscure,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) {
                                    if (!_busy) _submit();
                                  },
                                  decoration: InputDecoration(
                                    labelText: context.tr('login.password'),
                                    prefixIcon:
                                        const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscure
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      onPressed: () =>
                                          setState(() => _obscure = !_obscure),
                                    ),
                                  ),
                                  validator: (v) => (v ?? '').length < 6
                                      ? context.tr('auth.passwordShort')
                                      : null,
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 16),
                                  _Note(
                                    text: _error!,
                                    color: theme.colorScheme.error,
                                    icon: Icons.error_outline,
                                  ),
                                ],
                                if (_info != null) ...[
                                  const SizedBox(height: 16),
                                  _Note(
                                    text: _info!,
                                    color: LuxuryColors.turquoise,
                                    icon: Icons.mark_email_read_outlined,
                                  ),
                                ],
                                const SizedBox(height: 22),
                                FilledButton(
                                  onPressed: _busy ? null : _submit,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size.fromHeight(54),
                                  ),
                                  child: _busy
                                      ? const SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          context.tr(
                                            _register
                                                ? 'auth.register'
                                                : 'login.submit',
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 10),
                                TextButton(
                                  onPressed: _busy ? null : _toggleMode,
                                  child: Text(
                                    context.tr(
                                      _register
                                          ? 'auth.haveAccount'
                                          : 'auth.noAccount',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFDDE3F5),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeData theme) {
    return Column(
      children: [
        Container(
          height: 68,
          width: 68,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2EE6D6), Color(0xFF1B7FA8)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D2EE6D6),
                blurRadius: 28,
                offset: Offset(0, 10),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.travel_explore,
            color: Color(0xFF06110F),
            size: 34,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'MACAVELA',
          style: theme.textTheme.headlineMedium?.copyWith(
            letterSpacing: 2.4,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(_register ? 'auth.registerTitle' : 'auth.loginTitle'),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: LuxuryColors.muted,
          ),
        ),
      ],
    );
  }

  Widget _panel(Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      decoration: BoxDecoration(
        color: const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 32,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.color, required this.icon});

  final String text;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(LuxuryRadii.sm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
