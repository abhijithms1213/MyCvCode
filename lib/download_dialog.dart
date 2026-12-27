import 'package:flutter/material.dart';
import 'gmail.dart';
import 'resume_document.dart';

typedef DownloadChoice = ({bool compose, ResumeDocument document});

Future<DownloadChoice?> showDownloadDialog(
  BuildContext context,
  ResumeDocument doc, {
  required bool android,
}) {
  return showDialog<DownloadChoice>(
    context: context,
    builder: (_) => _DownloadDialog(document: doc, android: android),
  );
}

class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({required this.document, required this.android});
  final ResumeDocument document;
  final bool android;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  bool compose = false;
  String? error;
  late final recipient = TextEditingController(text: widget.document.recipient);
  late final subject = TextEditingController(text: widget.document.subject);
  late final body = TextEditingController(text: widget.document.body);

  @override
  void dispose() {
    recipient.dispose();
    subject.dispose();
    body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.document;
    final android = widget.android;
    void confirm() {
      final draft = ResumeDocument(
        latex: doc.latex,
        pdfName: doc.pdfName,
        gmailEnabled: doc.gmailEnabled,
        fillEnabled: doc.fillEnabled,
        hasEnd: doc.hasEnd,
        recipient: recipient.text.trim(),
        subject: subject.text.trim(),
        body: body.text,
      );
      if (compose && draft.draftError != null) {
        setState(() => error = draft.draftError);
        return;
      }
      Navigator.pop(context, (compose: compose, document: draft));
    }

    Widget field(
      String label,
      TextEditingController controller, {
      bool multiline = false,
      bool email = false,
    }) {
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: TextFormField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
          keyboardType: email
              ? TextInputType.emailAddress
              : multiline
              ? TextInputType.multiline
              : TextInputType.text,
          autocorrect: !email,
          minLines: multiline ? 5 : 1,
          maxLines: multiline ? 10 : 1,
          textInputAction: multiline
              ? TextInputAction.newline
              : TextInputAction.next,
          onChanged: (_) {
            if (error != null) setState(() => error = null);
          },
        ),
      );
    }

    return AlertDialog(
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      title: const Text('Download PDF?'),
      content: SizedBox(
        width: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              doc.pdfName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (android) ...[
              const SizedBox(height: 12),
              const Text('A new copy will be saved in Downloads/MyCvCode.'),
            ],
            if (doc.gmailEnabled) ...[
              const Divider(height: 28),
              if (!doc.hasEnd)
                const Text(
                  'Add % END to the Gmail block in the editor to enable the draft.',
                )
              else if (!supportsGmail)
                const Text('Open this document on Android or iOS to use Gmail.')
              else ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('Open Gmail draft'),
                  value: compose,
                  onChanged: (v) => setState(() {
                    compose = v ?? false;
                    error = null;
                  }),
                ),
                if (compose) ...[
                  if (doc.fillEnabled)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Theme.of(
                              context,
                            ).colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Replace all placeholders and read carefully before sending. '
                              'Check details such as [current_ctc], [expected_ctc], '
                              'and [notice_period] in the email below.',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  // Text(
                  //   'Editing here? Swipe Gmail away from Recents before confirming to avoid reopening an old draft.',
                  //   style: Theme.of(context).textTheme.bodySmall,
                  // ),
                  field('To', recipient, email: true),
                  field('Subject', subject),
                  field('Body', body, multiline: true),
                  const SizedBox(height: 12),
                  Text(
                    isIOS
                        ? 'Save the PDF to Files, then attach it manually in Gmail. Review and tap Send yourself.'
                        : 'Review the attached PDF and message in Gmail, then tap Send yourself.',
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
      actions: [
        if (error != null)
          SizedBox(
            width: double.maxFinite,
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: confirm,
          child: Text(compose ? 'Download & open Gmail' : 'Download'),
        ),
      ],
    );
  }
}
