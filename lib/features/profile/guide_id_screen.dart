import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../models/sb_models.dart';
import '../../core/app_theme.dart';

/// Bələdçi vəsiqəsi: real ad, bələdçi kodu və təsdiq statusu.
class GuideIdScreen extends StatelessWidget {
  const GuideIdScreen({super.key, required this.me});

  final GuideInfo me;

  Color get _statusColor {
    switch (me.verification) {
      case 'verified':
        return LuxuryColors.success;
      case 'rejected':
        return LuxuryColors.danger;
      default:
        return LuxuryColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('profile.guideId'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF0B1F3A), Color(0xFF24476B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.travel_explore, color: Colors.white),
                    const SizedBox(width: 8),
                    Text(context.tr('guideId.brand'),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: Colors.white70,
                          letterSpacing: 1,
                        )),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: _statusColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        me.verificationLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 26),
                Text(
                  me.fullName.isEmpty
                      ? context.tr('common.noName')
                      : me.fullName,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Field(
                        label: context.tr('profile.guideCode'),
                        value: me.guideCode.isEmpty ? '—' : me.guideCode,
                      ),
                    ),
                    Expanded(
                      child: _Field(
                        label: context.tr('auth.phone'),
                        value: me.phone.isEmpty ? '—' : me.phone,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _Field(
                  label: context.tr('profile.email'),
                  value: me.email.isEmpty ? '—' : me.email,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (me.verification != 'verified')
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3BF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.tr('guideId.pending'),
                style: const TextStyle(color: Color(0xFF664D03)),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            context.tr('guideId.note'),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(height: 3),
        Text(value,
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
