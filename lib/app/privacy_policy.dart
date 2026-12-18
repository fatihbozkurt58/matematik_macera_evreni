import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const privacyPolicyUrl = 'https://matematik-macera-destek.web.app/gizlilik/';

class PrivacyPolicyButton extends StatelessWidget {
  const PrivacyPolicyButton({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.privacy_tip_outlined, size: 18),
    label: const Text('Gizlilik politikası'),
    onPressed: () => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const _PrivacyPolicyPage())),
  );
}

class _PrivacyPolicyPage extends StatelessWidget {
  const _PrivacyPolicyPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gizlilik politikası')),
    body: SafeArea(
      child: FutureBuilder<String>(
        future: rootBundle.loadString('assets/legal/gizlilik.txt'),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              SelectableText(
                snapshot.data ?? 'Gizlilik politikası yüklenemedi.',
              ),
              const SizedBox(height: 16),
              const SelectableText(privacyPolicyUrl),
            ],
          );
        },
      ),
    ),
  );
}
