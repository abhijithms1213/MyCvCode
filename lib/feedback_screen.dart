import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class FeedbackScreen extends StatelessWidget {
  const FeedbackScreen({super.key, required this.email});

  final String email;

  static const _issues = [
    (Icons.edit_note, 'Editing or pasting LaTeX'),
    (Icons.picture_as_pdf_outlined, 'PDF generation or preview'),
    (Icons.file_download_outlined, 'Downloading or sharing a PDF'),
    (Icons.mail_outline, 'Gmail drafts or attachments'),
    (Icons.bug_report_outlined, 'App crashes or freezes'),
    (Icons.help_outline, 'Other issue'),
  ];

  Future<void> _compose(
    BuildContext context,
    String topic, {
    bool issue = true,
  }) async {
    final subject = Uri.encodeComponent('MyCvCode — $topic');
    final body = Uri.encodeComponent(
      issue
          ? 'Hi Abhijith,\n\nI had a problem with MyCvCode.\n\nWhat happened:\n\nWhat I expected:\n\nSteps to reproduce:\n'
          : 'Hi Abhijith,\n\n',
    );
    final query = 'subject=$subject&body=$body';
    final mailto = Uri.parse('mailto:$email?$query');
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final opened = await const MethodChannel(
          'mycvcode/gmail',
        ).invokeMethod<bool>('feedback', mailto.toString());
        if (opened == true) return;
      } else if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final gmail = Uri.parse(
          'googlegmail://co?to=${Uri.encodeComponent(email)}&$query',
        );
        if (await launchUrl(gmail, mode: LaunchMode.externalApplication)) {
          return;
        }
      }
    } on PlatformException {
      // Use the default email app if Gmail is unavailable.
    } on MissingPluginException {
      // Older installations can still open mailto links.
    }
    try {
      if (await launchUrl(mailto, mode: LaunchMode.externalApplication)) return;
    } on PlatformException {
      // Offer the address directly below.
    } on MissingPluginException {
      // The native launcher may be missing.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('No email app available. Contact $email.'),
          action: SnackBarAction(
            label: 'Copy email',
            onPressed: () => Clipboard.setData(ClipboardData(text: email)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Complaints & feedback')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                Text(
                  'Choose a topic to open an email draft to $email. Review it and tap Send when ready.',
                ),
                const SizedBox(height: 20),
                Text('Report a problem', style: text.titleMedium),
                Card.outlined(
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    children: [
                      for (final (icon, topic) in _issues)
                        ListTile(
                          leading: Icon(icon),
                          title: Text(topic),
                          trailing: const Icon(Icons.open_in_new, size: 18),
                          onTap: () => _compose(context, topic),
                        ),
                    ],
                  ),
                ),
                Card.filled(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.chat_bubble_outline),
                    title: const Text('General feedback'),
                    subtitle: const Text(
                      'Share an idea or tell me about your experience.',
                    ),
                    trailing: const Icon(Icons.open_in_new, size: 18),
                    onTap: () =>
                        _compose(context, 'General feedback', issue: false),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Your resume and personal details are never attached automatically.',
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
