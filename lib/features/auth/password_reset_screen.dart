import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/email_utils.dart';
import '../../core/ui_kit.dart';
import '../../data/password_reset_api.dart';

/// «Parolu unutdum»: e-poçta bərpa linki → link açılır → yeni parol.
///
/// Link Supabase Auth-un «Reset Password» məktubu ilə göndərilir və
/// `macavela://reset-password` ünvanına qayıdır. [linkMode] `true` olduqda
/// ekran birbaşa yeni parol addımından başlayır.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    super.key,
    this.linkMode = false,
    this.initialError,
  });

  /// Link artıq açılıb, sessiya hazırdır — yalnız yeni parol qalır.
  final bool linkMode;

  /// Ekran açılan kimi göstəriləcək xəta (məsələn, vaxtı bitmiş link).
  final String? initialError;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  late int _step;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;
  int _seconds = 0;
  Timer? _timer;
  String _address = '';

  @override
  void initState() {
    super.initState();
    _step = widget.linkMode ? 3 : 1;
    _error = widget.linkMode ? null : widget.initialError;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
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
      final res = await PasswordResetApi.sendLink(email);
      if (!mounted) return;
      if (res.ok) {
        _address = email;
        _startCountdown(60);
        setState(() {
          _step = 2;
          _info = resend
              ? 'Link yenidən göndərildi.'
              : 'E-poçtunuza bərpa linki göndərildi.';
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
        _timer?.cancel();
        setState(() {
          _step = 4;
          _info = null;
          _seconds = 0;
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

  void _backToEmail() {
    _timer?.cancel();
    setState(() {
      _step = 1;
      _error = null;
      _info = null;
      _seconds = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final subtitle = switch (_step) {
      1 => 'E-poçtunuza bərpa linki göndərəcəyik. Linki açıb yeni parol '
          'təyin edəcəksiniz.',
      2 => 'E-poçtunuzu açın və linkə basın. Link bu telefonda açılmalıdır.',
      3 => 'Link təsdiqləndi. Yeni parolunuzu yazın.',
      _ => 'Yeni parolla hesabınıza daxil ola bilərsiniz.',
    };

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
                            : switch (_step) {
                                1 => () =>
                                    Navigator.of(context).maybePop(),
                                2 => _backToEmail,
                                4 => () => Navigator.of(context)
                                    .popUntil((route) => route.isFirst),
                                _ => null,
                              },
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
                      subtitle,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.all(20),
                      child: _step == 1
                          ? _buildEmailStep(context)
                          : _step == 2
                              ? _buildLinkSentStep(context)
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
                    if (_step == 1) ...[
                      const SizedBox(height: 14),
                      Text(
                        'E-poçtda yalnız parolu yeniləmək üçün link olacaq. '
                        'Bələdçi kodu bərpası ayrıca SMS ilə edilir.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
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
          child: _busy ? _spinner() : const Text('Link göndər'),
        ),
      ],
    );
  }

  Widget _buildLinkSentStep(BuildContext context) {
    final mm = (_seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_seconds % 60).toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Link göndərildi: $_address',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        Text(
          'E-poçtunuzu açın və məktubdakı «Reset password» linkinə basın. '
          'Link tətbiqi açacaq.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Link 5 dəqiqə qüvvədədir. E-poçt gəlmədisə, Spam qovluğunu yoxlayın.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 14),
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
                child: const Text('Linki yenidən göndər'),
              ),
          ],
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _backToEmail,
          child: const Text('E-poçtu dəyiş'),
        ),
      ],
    );
  }

  Widget _buildPasswordStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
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
          'Yeni parolla hesabınıza daxil ola bilərsiniz. Təhlükəsizlik üçün '
          'çıxış edib yeni parolla yenidən daxil olun.',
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
