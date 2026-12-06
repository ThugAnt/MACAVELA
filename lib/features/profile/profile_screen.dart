import 'package:flutter/material.dart';

import '../../core/api_client.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isAdmin = ApiClient.instance.isAdmin;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            leading: Icon(
              isAdmin ? Icons.admin_panel_settings : Icons.person_outline,
              color: isAdmin ? scheme.primary : null,
            ),
            title: Text(isAdmin ? 'Administrator' : 'Bələdçi'),
            subtitle: Text(
              isAdmin
                  ? 'Test rejimi: admin123 hesabı'
                  : 'Server hesabı ilə daxil olunub',
            ),
          ),
          if (isAdmin) ...[
            const SizedBox(height: 8),
            Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.science_outlined,
                            color: scheme.onSecondaryContainer),
                        const SizedBox(width: 8),
                        Text(
                          'Admin test rejimi',
                          style: TextStyle(
                            color: scheme.onSecondaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Xəritədəki tərəfdaşlar, balans və arxiv nümunə '
                      'məlumatlardır. Onlar serverə göndərilmir və real hesab '
                      'kimi sayılmır.',
                      style: TextStyle(color: scheme.onSecondaryContainer),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('MACAVELA'),
            subtitle: Text('Versiya 0.1.0'),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: () => ApiClient.instance.logout(),
            child: const Text('Çıxış'),
          ),
        ],
      ),
    );
  }
}
