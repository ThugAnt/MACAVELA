import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/phone_utils.dart';
import '../../core/ui_kit.dart';
import '../../data/phone_auth_api.dart';
import '../../models/sb_models.dart';

/// Daxil olmuş istifadəçi üçün telefon nömrəsinin real SMS OTP ilə təsdiqi.
///
/// Kod Supabase Auth vasitəsilə göndərilir və təsdiqdən sonra telefon cari
/// Auth istifadəçisi ilə əlaqələndirilir. `profiles.phone` yazmaq kifayət deyil.
class PhoneVerifyScreen extends StatefulWidget {
  const PhoneVerifyScreen({super.key, required this.me});

  final GuideInfo me;

  @override
  State<PhoneVerifyScreen> createState() => _PhoneVerifyScreenState();
}

class _PhoneVerifyScreenState extends State<PhoneVerifyScreen> {
  late final TextEditingController _phone;
  final _code = TextEditingController();

  int _step = 1;
  bool _busy = false;
  String? _error;
  String? _info;
  int _seconds = 0;
  Timer? _timer;
  String _normalized = '';

  @override
  void initState() {
    super.initState();
    final saved = normalizePhoneE164(widget.me.phone);
    _phone = TextEditingController(text: saved ?? widget.me.phone);
  }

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
      setState(() => _seconds = _seconds > 0 ? _seconds - 1 : 0);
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
      final res = await PhoneAuthApi.startVerification(phone);
      if (!mounted) return;
      if (res.ok) {
        _normalized = phone;
        _code.clear();
        _startCountdown(res.resendAfter);
        setState(() {
          _step = 2;
          _info = resend
              ? 'Kod yenidən göndərildi.'
              : 'SMS kodu göndərildi. Kodu daxil edib təsdiqləyin.';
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
      final res = await PhoneAuthApi.verifyVerification(_normalized, code);
      if (!mounted) return;
      if (res.ok) {
        try {
          await Supabase.instance.client.auth.refreshSession();
        } catch (_) {
          // Sessiya yenilənmədi — profil serverdən yenə oxunur.
        }
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else {
        setState(() => _error = res.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mm = (_seconds ~/ 60).toString().padLeft(2, '0');
    final ss = (_seconds % 60).toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: const Text('Telefon təsdiqi')),
      body: AppBackground(
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                widget.me.phoneVerified
                                    ? Icons.verified_outlined
                                    : Icons.phone_iphone,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.me.phoneVerified
                                          ? 'Telefon təsdiqlənib'
                                          : 'Telefon təsdiqlənməyib',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      widget.me.phone.isEmpty
                                          ? 'Nömrə əlavə edilməyib'
                                          : formatPhoneE164(
                                              widget.me.phone,
                                            ),
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Real SMS ilə 6 rəqəmli kod göndərilir. Təsdiqdən '
                            'sonra nömrə hesabınıza bağlanır və hesab kodunuzu '
                            'bərpa etmək üçün istifadə olunur.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    MacavelaGlassSurface(
                      padding: const EdgeInsets.all(20),
                      child: _step == 1
                          ? _buildPhoneStep(context)
                          : _buildCodeStep(context, mm, ss),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      _Note(text: _error!, color: scheme.error),
                    ],
                    if (_info != null) ...[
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
          'Nömrə beynəlxalq E.164 formatında saxlanılır (+994...).',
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

  Widget _buildCodeStep(BuildContext context, String mm, String ss) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Kod göndərildi: ${formatPhoneE164(_normalized)}',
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
