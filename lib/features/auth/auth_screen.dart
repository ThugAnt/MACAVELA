import 'package:flutter/material.dart';

import '../../core/ui_kit.dart';
import '../../data/supabase_api.dart';
import 'password_reset_screen.dart';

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
      body: AppBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      MacavelaLogo(
                        height: 96,
                        alignment: Alignment.centerLeft,
                        color: theme.brightness == Brightness.dark
                            ? Colors.white
                            : null,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _register ? 'Hesab yaradın' : 'Hesabınıza daxil olun',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(color: theme.hintColor),
                      ),
                      const SizedBox(height: 28),
                      if (_register) ...[
                        TextFormField(
                          controller: _fullName,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Ad, soyad',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (v) => (v ?? '').trim().length < 3
                              ? 'Adınızı yazın'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Telefon',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Hesabın növü',
                          style: theme.textTheme.labelLarge,
                        ),
                        const SizedBox(height: 8),
                        SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<String>(
                              value: 'guide',
                              icon: Icon(Icons.travel_explore, size: 18),
                              label: Text('Bələdçi'),
                            ),
                            ButtonSegment<String>(
                              value: 'business',
                              icon: Icon(Icons.storefront_outlined, size: 18),
                              label: Text('Mağaza sahibi'),
                            ),
                          ],
                          selected: <String>{_role},
                          onSelectionChanged: (value) =>
                              setState(() => _role = value.first),
                        ),
                        if (_role == 'business')
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Mağaza sahibi hesabı admin təsdiqindən sonra '
                              'açılır.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'E-poçt',
                          prefixIcon: Icon(Icons.mail_outline),
                        ),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (!t.contains('@') || !t.contains('.')) {
                            return 'Düzgün e-poçt yazın';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: 'Parol',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        validator: (v) => (v ?? '').length < 6
                            ? 'Parol ən azı 6 simvol olmalıdır'
                            : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        _Note(text: _error!, color: theme.colorScheme.error, icon: Icons.error_outline_rounded),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 16),
                        _Note(text: _info!, color: theme.colorScheme.primary, icon: Icons.info_outline_rounded),
                      ],
                      const SizedBox(height: 22),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: _busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(_register ? 'Qeydiyyatdan keç' : 'Daxil ol'),
                      ),
                      if (!_register) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  const PasswordResetScreen(),
                                            ),
                                          ),
                                  child: const Text('Parolu unutdum'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => setState(() {
                                            _register = true;
                                            _error = null;
                                            _info = null;
                                          }),
                                  child: const Text('Qeydiyyatdan keç'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _register = false;
                                    _error = null;
                                    _info = null;
                                  }),
                          child: const Text('Hesabım var — daxil ol'),
                        ),
                      ],
                    ],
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
            gradient: goldGradient,
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.travel_explore,
            color: LuxuryPalette.dark.onGold,
            size: 34,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'MACAVELA',
          style: theme.textTheme.headlineMedium?.copyWith(
            letterSpacing: 4,
            fontWeight: FontWeight.w700,
            color: LuxuryColors.textPrimary,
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
    return LuxuryCard(
      radius: LuxuryRadii.xl,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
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
