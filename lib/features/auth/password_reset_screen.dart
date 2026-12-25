import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/email_utils.dart';
import '../../core/ui_kit.dart';
import '../../data/password_reset_api.dart';

/// «Parolu unutdum»: e-poçta 6 rəqəmli kod → kod yoxlanır → yeni parol.
///
/// Kod Supabase Auth-un «Reset Password» məktubu ilə göndərilir.
/// Axın: e-poçt → kod → yeni parol → hazırdır.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key});

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  int _step = 1;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;
  int _seconds = 0;
  Timer? _timer;
  String _address = '';

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _seconds = seconds < 0 ? 0 : seconds);
    if (_seconds == 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _seconds = _seconds > 0 ? _seconds - 1 : 0);
      if (_seconds == 0) t.cancel();
    });
  }

  Future<void> _send({bool resend = false}) async {
    final email = _email.text.trim();
    if (!isValidEmail(email)) {
      setState(() => _error = 'Düzgün e-poçt ünvanı yazın.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final res = await PasswordResetApi.sendCode(email);
      if (!mounted) return;
      if (res.ok) {
        _address = email;
        _code.clear();
        _startCountdown(60);
        setState(() {
          _step = 2;
          _info = resend
              ? 'Kod yenidən göndərildi.'
              : 'E-poçtunuza 6 rəqəmli kod göndərildi.';
        });
      } else {
        setState(() => _error = res.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (code.length != 6) {
      setState(() => _error = '6 rəqəmli kodu daxil edin.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final res = await PasswordResetApi.verifyCode(_address, code);
      if (!mounted) return;
      if (res.ok) {
        _timer?.cancel();
        _password.clear();
        _confirm.clear();
        setState(() {
          _step = 3;
          _seconds = 0;
          _obscure = true;
        });
      } else {
        setState(() => _error = res.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update() async {
    final pw = _password.text;
    if (pw.length < PasswordResetApi.minPasswordLength) {
      setState(() => _error = 'Parol ən azı 6 simvol olmalıdır.');
      return;
    }
    if (pw != _confirm.text) {
      setState(() => _error = 'Parollar uyğun gəlmir.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final res = await PasswordResetApi.updatePassword(pw);
      if (!mounted) return;
      if (res.ok) {
        _password.clear();
        _confirm.clear();
        setState(() {
          _step = 4;
          _info = null;
        });
      } else {
        setState(() => _error = res.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await PasswordResetApi.cancel();
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Geri',
                        onPressed: _busy
                            ? null
                            : (_step == 1
                                ? () => Navigator.of(context).maybePop()
                                : (_step == 4
                                    ? () => Navigator.of(context)
                                        .popUntil((route) => route.isFirst)
                                    : null)),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    MacavelaLogo(
                      height: 76,
                      color: isDark ? Colors.white : null,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Parolu bərpa et',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'E-poçtunuza 6 rəqəmli kod göndərəcəyik. Kodla yeni parol '
                      'təyin edəcəksiniz.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.all(20),
                      child: _step == 1
                          ? _buildEmailStep(context)
                          : _step == 2
                              ? _buildCodeStep(context)
                              : _step == 3
                                  ? _buildPasswordStep(context)
                                  : _buildDoneStep(context),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      _Note(text: _error!, color: scheme.error),
                    ],
                    if (_info != null && _step < 4) ...[
                      const SizedBox(height: 14),
                      _Note(text: _info!, color: scheme.primary),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _spinner() => const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );

  Widget _buildEmailStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'E-poçt',
            prefixIcon: Icon(Icons.mail_outline),
          ),
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: 8),
        const Text(
          'Hesabınıza bağlı e-poçt ünvanını yazın.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : () => _send(),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy ? _spinner() : const Text('Kod göndər'),
        ),
      ],
    );
  }

  Widget _buildCodeStep(BuildContext context) {
    final mm = (_seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_seconds % 60).toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kod göndərildi: $_address',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          'E-poçt gəlmədisə, Spam qovluğunu yoxlayın.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          style: const TextStyle(
            fontSize: 26,
            letterSpacing: 10,
            fontWeight: FontWeight.w700,
          ),
          decoration: const InputDecoration(
            counterText: '',
            hintText: '••••••',
            labelText: '6 rəqəmli kod',
          ),
          onSubmitted: (_) => _verify(),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Kod məktubda göstərilən müddət qədər qüvvədədir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (_seconds > 0)
              Text(
                'Yenidən göndər: $mm:$ss',
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              TextButton(
                onPressed: _busy ? null : () => _send(resend: true),
                child: const Text('Kodu yenidən göndər'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _busy ? null : _verify,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy ? _spinner() : const Text('Təsdiq et'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy
              ? null
              : () {
                  _timer?.cancel();
                  setState(() {
                    _step = 1;
                    _error = null;
                    _info = null;
                    _seconds = 0;
                    _code.clear();
                  });
                },
          child: const Text('E-poçtu dəyiş'),
        ),
      ],
    );
  }

  Widget _buildPasswordStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kod təsdiqləndi. Yeni parolunuzu yazın.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _password,
          obscureText: _obscure,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Yeni parol',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(_obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirm,
          obscureText: _obscure,
          textInputAction: TextInputAction.done,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Yeni parol (təkrar)',
            prefixIcon: Icon(Icons.lock_outline),
          ),
          onSubmitted: (_) => _update(),
        ),
        const SizedBox(height: 8),
        const Text(
          'Parol ən azı 6 simvol olmalıdır.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : _update,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy ? _spinner() : const Text('Parolu yenilə'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text('İmtina et'),
        ),
      ],
    );
  }

  Widget _buildDoneStep(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.verified_outlined, size: 52, color: scheme.primary),
        const SizedBox(height: 10),
        Text(
          'Parol yeniləndi',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'Yeni parolla hesabınıza daxil ola bilərsiniz.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy
              ? null
              : () => Navigator.of(context).popUntil((route) => route.isFirst),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: const Text('Tətbiqə keç'),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(text, style: TextStyle(color: color)),
    );
  }
}
