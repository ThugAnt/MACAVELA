import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/phone_utils.dart';
import '../../core/ui_kit.dart';
import '../../data/phone_auth_api.dart';

/// «Hesab kodunu bərpa et»: təsdiqlənmiş telefon nömrəsinə real SMS OTP.
///
/// Axın: nömrə → SMS kodu → server yoxlaması → yalnız öz hesab kodu.
class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({super.key});

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  final _phone = TextEditingController();
  final _code = TextEditingController();

  int _step = 1;
  bool _busy = false;
  String? _error;
  String? _info;
  int _seconds = 0;
  Timer? _timer;
  String _normalized = '';
  PhoneRecoveryResult? _result;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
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
      setState(() {
        _seconds = _seconds > 0 ? _seconds - 1 : 0;
      });
      if (_seconds == 0) t.cancel();
    });
  }

  Future<void> _send({bool resend = false}) async {
    final phone = normalizePhoneE164(_phone.text);
    if (phone == null) {
      setState(() => _error = 'Düzgün telefon nömrəsi yazın.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final res = await PhoneAuthApi.startRecovery(phone);
      if (!mounted) return;
      if (res.ok) {
        _normalized = phone;
        _code.clear();
        _startCountdown(res.resendAfter);
        setState(() {
          _step = 2;
          _info = resend
              ? 'Kod yenidən göndərildi.'
              : 'Əgər bu nömrə təsdiqlənmişdirsə, SMS kodu göndərildi.';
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
      final res = await PhoneAuthApi.verifyRecovery(_normalized, code);
      if (!mounted) return;
      if (res.hasSession) {
        _timer?.cancel();
        setState(() {
          _result = res;
          _step = 3;
          _seconds = 0;
        });
      } else {
        setState(() => _error = res.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continue() async {
    final result = _result;
    if (result == null || !result.hasSession) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await PhoneAuthApi.activateSession(result);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Giriş alınmadı. Yenidən cəhd edin.');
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
                            : () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back),
                      ),
                    ),
                    MacavelaLogo(
                      height: 76,
                      color: isDark ? Colors.white : null,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Hesab kodunu bərpa et',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Təsdiqlənmiş telefon nömrənizə 6 rəqəmli SMS kodu '
                      'göndərəcəyik.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.all(20),
                      child: _step == 1
                          ? _buildPhoneStep(context)
                          : _step == 2
                              ? _buildCodeStep(context)
                              : _buildResultStep(context),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      _Note(text: _error!, color: scheme.error),
                    ],
                    if (_info != null && _step != 3) ...[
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

  Widget _buildPhoneStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Telefon nömrəsi',
            hintText: '+994 50 123 45 67',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: 8),
        const Text(
          'Nömrə E.164 formatında saxlanılır. Azərbaycan nömrələri üçün '
          '+994 avtomatik əlavə olunur.',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : () => _send(),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('SMS kodu göndər'),
        ),
      ],
    );
  }

  Widget _buildCodeStep(BuildContext context) {
    final label = formatPhoneE164(_normalized);
    final mm = (_seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_seconds % 60).toString().padLeft(2, '0');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kod göndərildi: $label',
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
              'Kod 5 dəqiqə qüvvədədir.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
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
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy ? null : _verify,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Təsdiq et'),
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
          child: const Text('Nömrəni dəyiş'),
        ),
      ],
    );
  }

  Widget _buildResultStep(BuildContext context) {
    final r = _result!;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.verified_outlined, size: 52, color: scheme.primary),
        const SizedBox(height: 10),
        Text(
          'Hesab tapıldı',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          'Telefon nömrəsi təsdiqləndi. Yalnız sizin hesab məlumatınız '
          'göstərilir.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 18),
        _InfoRow(label: 'Ad, soyad', value: r.fullName.isEmpty ? '—' : r.fullName),
        const SizedBox(height: 10),
        _InfoRow(label: 'Hesab növü', value: r.roleLabel),
        if (r.guideCode.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.30),
              ),
            ),
            child: Column(
              children: [
                Text(
                  'Hesab kodu',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                SelectableText(
                  r.guideCode,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _continue,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Tətbiqə keç'),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy
              ? null
              : () => Navigator.of(context).popUntil((route) => route.isFirst),
          child: const Text('Giriş ekranına qayıt'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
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
