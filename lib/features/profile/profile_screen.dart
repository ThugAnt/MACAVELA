import 'package:flutter/material.dart';

import '../../core/api_client.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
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
