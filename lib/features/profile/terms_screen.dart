import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_settings.dart';

class TermsScreen extends StatelessWidget {
  const TermsScreen({super.key});

  static const String privacyPolicyUrl =
      'https://macavela-legal-yfa20k-preview.freebuff.site/privacy';
  static const String deleteAccountUrl =
      'https://macavela-legal-yfa20k-preview.freebuff.site/delete-account';

  Future<void> _openLink(BuildContext context, String url) async {
    final uri = Uri.tryParse(url);
    final ok = uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('terms.linkFailed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('terms.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            context.tr('terms.body'),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            context.tr('terms.legalHeading'),
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _linkTile(
            context,
            context.tr('terms.privacyHeading'),
            privacyPolicyUrl,
          ),
          _linkTile(
            context,
            context.tr('terms.deleteAccountLink'),
            deleteAccountUrl,
          ),
        ],
      ),
    );
  }

  Widget _linkTile(BuildContext context, String label, String url) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => _openLink(context, url),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        child: Row(
          children: [
            Icon(Icons.link_rounded, size: 20, color: scheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline,
                      decorationColor: scheme.primary,
                    ),
              ),
            ),
            Icon(Icons.open_in_new_rounded, size: 16, color: scheme.primary),
          ],
        ),
      ),
    );
  }
}
