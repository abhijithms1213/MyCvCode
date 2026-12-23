import 'package:flutter/material.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({
    super.key,
    required this.developer,
    required this.email,
    required this.onContact,
  });

  final String developer;
  final String email;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const sections = [
      (
        'Data collection',
        'We do not collect personal information through MyCvCode or track your activity. The app sends no data to servers we operate.',
      ),
      (
        'PDF generation',
        'To generate a PDF, MyCvCode sends your LaTeX and any personal details it contains directly to a third-party compiler, latex.ytotech.com. It removes recognized filename and Gmail metadata first. The compiler’s retention period is unknown.',
      ),
      (
        'Storage',
        'Edits and previews stay in memory during your session. Your theme is saved locally. Delete downloaded PDFs in your file manager. Temporary copies may remain in the app cache.',
      ),
      (
        'Sharing and Gmail',
        'You choose which apps receive your PDF. If you open a Gmail draft, Gmail receives the email details and, on Android, the PDF. Only you can send it.',
      ),
      (
        'Clipboard and payments',
        'Paste reads your clipboard. Buy me a coffee copies the developer’s UPI ID. MyCvCode does not track payments.',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
              children: [
                Text(
                  'MyCvCode · Updated 23 December 2026',
                  style: theme.textTheme.bodySmall,
                ),
                for (final (heading, text) in sections) ...[
                  const SizedBox(height: 22),
                  Text(heading, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                  ),
                ],
                const SizedBox(height: 24),
                const Divider(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
