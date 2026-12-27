import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'gmail.dart';
import 'resume_document.dart';

const _conflictChoiceKey = 'pdfConflictChoice';

typedef DownloadChoice = ({
  bool compose,
  ResumeDocument document,
  String conflictChoice,
});

Future<DownloadChoice?> showDownloadDialog(
  BuildContext context,
  ResumeDocument doc, {
  required bool android,
}) async {
  var savedChoice = 'numbered';
  var nameExists = false;
  var lookupFailed = false;
  String? numberedName;
  if (android) {
    try {
      final stored = await SharedPreferencesAsync().getString(
        _conflictChoiceKey,
      );
      if (const ['numbered', 'swap', 'overwrite'].contains(stored)) {
        savedChoice = stored!;
      }
    } catch (_) {
      // Use the default when preferences are unavailable.
    }
    try {
      const channel = MethodChannel('mycvcode/downloads');
      final entries = await channel.invokeListMethod<dynamic>('list') ?? [];
      nameExists = entries.any(
        (item) =>
            ((item as Map)['name'] as String).toLowerCase() ==
            doc.pdfName.toLowerCase(),
      );
      final stem = doc.pdfName.substring(0, doc.pdfName.length - 4);
      final pattern = RegExp(
        '^${RegExp.escape(stem)}(?: |_)\\((\\d+)\\)\\.pdf\$',
        caseSensitive: false,
      );
      var highest = 0;
      for (final item in entries) {
        final match = pattern.firstMatch((item as Map)['name'] as String);
        final number = match == null ? null : int.tryParse(match[1]!);
        if (number != null && number > highest) highest = number;
      }
      numberedName = '$stem (${highest + 1}).pdf';
    } catch (_) {
      lookupFailed = true;
    }
  }
  if (!context.mounted) return null;
  return showDialog<DownloadChoice>(
    context: context,
    builder: (_) => _DownloadDialog(
      document: doc,
      android: android,
      initialChoice: savedChoice,
      nameExists: nameExists,
      lookupFailed: lookupFailed,
      numberedName: numberedName,
    ),
  );
}

class _DownloadDialog extends StatefulWidget {
  const _DownloadDialog({
    required this.document,
    required this.android,
    required this.initialChoice,
    required this.nameExists,
    required this.lookupFailed,
    required this.numberedName,
  });
  final ResumeDocument document;
  final bool android;
  final String initialChoice;
  final bool nameExists;
  final bool lookupFailed;
  final String? numberedName;

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  bool compose = false;
  late String conflictChoice = widget.initialChoice;
  late String? numberedName = widget.numberedName;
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
      Navigator.pop(context, (
        compose: compose,
        document: draft,
        conflictChoice: widget.nameExists ? conflictChoice : 'numbered',
      ));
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
              widget.nameExists && conflictChoice == 'numbered'
                  ? numberedName ?? doc.pdfName
                  : doc.pdfName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (android) ...[
              const SizedBox(height: 12),
              const Text('A new copy will be saved in Downloads/MyCvCode.'),
              if (widget.lookupFailed)
                const Text(
                  'Could not check for an existing filename. A numbered copy will be used if needed.',
                ),
              if (widget.nameExists) ...[
                const SizedBox(height: 12),
                Material(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                  child: ListTile(
                    leading: const Icon(Icons.file_copy_outlined),
                    title: Text(
                      'Existing filename found',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    subtitle: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Selected: '),
                          TextSpan(
                            text: conflictChoice == 'numbered'
                                ? 'Save as numbered'
                                : conflictChoice == 'swap'
                                ? 'Keep both'
                                : 'Overwrite',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const TextSpan(text: '\nTap to change approach'),
                        ],
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      const channel = MethodChannel('mycvcode/downloads');
                      String? existingId;
                      String? nextName;
                      String? lookupError;
                      try {
                        final entries =
                            await channel.invokeListMethod<dynamic>('list') ??
                            [];
                        final stem = doc.pdfName.substring(
                          0,
                          doc.pdfName.length - 4,
                        );
                        final pattern = RegExp(
                          '^${RegExp.escape(stem)}(?: |_)\\((\\d+)\\)\\.pdf\$',
                          caseSensitive: false,
                        );
                        var maxNumber = 0;
                        for (final item in entries) {
                          final entry = item as Map;
                          final name = entry['name'] as String;
                          if (name.toLowerCase() == doc.pdfName.toLowerCase()) {
                            existingId = entry['id'] as String;
                          }
                          final match = pattern.firstMatch(name);
                          final number = match == null
                              ? null
                              : int.tryParse(match[1]!);
                          if (number != null && number > maxNumber) {
                            maxNumber = number;
                          }
                        }
                        nextName = '$stem (${maxNumber + 1}).pdf';
                      } catch (_) {
                        lookupError = 'Could not check saved PDFs.';
                      }
                      if (!context.mounted) return;
                      var selection = conflictChoice;
                      final result = await showDialog<String>(
                        context: context,
                        builder: (dialogContext) => StatefulBuilder(
                          builder: (context, update) => AlertDialog(
                            title: const Text('If the PDF name exists'),
                            scrollable: true,
                            content: RadioGroup<String>(
                              groupValue: selection,
                              onChanged: (value) =>
                                  update(() => selection = value!),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final option in [
                                    (
                                      'numbered',
                                      'Save as numbered',
                                      'Keep the existing PDF and save the new PDF with a number.',
                                    ),
                                    (
                                      'swap',
                                      'Keep both (swap)',
                                      'Rename the existing PDF with a number and give the new PDF the original name.',
                                    ),
                                    (
                                      'overwrite',
                                      'Overwrite',
                                      'Permanently replace the existing PDF.',
                                    ),
                                  ])
                                    RadioListTile<String>(
                                      value: option.$1,
                                      title: Text(option.$2),
                                      subtitle: Text(option.$3),
                                    ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          const TextSpan(
                                            text: 'After Download\n',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          TextSpan(
                                            text: selection == 'overwrite'
                                                ? 'The existing PDF will be permanently replaced.\n\nNew file: ${doc.pdfName}'
                                                : selection == 'swap'
                                                ? 'The existing PDF will be renamed to ${nextName ?? 'a numbered name'}.\n\nNew file: ${doc.pdfName}'
                                                : 'The existing PDF stays unchanged.\n\nNew file: ${nextName ?? 'a numbered name'}',
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (lookupError != null || existingId == null)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        lookupError ??
                                            'No existing PDF with this name was found.',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            actions: [
                              TextButton.icon(
                                onPressed: existingId == null
                                    ? null
                                    : () async {
                                        try {
                                          await channel.invokeMethod<void>(
                                            'open',
                                            {'id': existingId},
                                          );
                                        } on PlatformException catch (e) {
                                          if (!dialogContext.mounted) return;
                                          ScaffoldMessenger.of(
                                            dialogContext,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                e.message ??
                                                    'Could not open the PDF.',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('View existing PDF'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(dialogContext, selection),
                                child: const Text('Done'),
                              ),
                            ],
                          ),
                        ),
                      );
                      if (result != null && mounted) {
                        setState(() {
                          conflictChoice = result;
                          if (nextName != null) numberedName = nextName;
                        });
                        try {
                          await SharedPreferencesAsync().setString(
                            _conflictChoiceKey,
                            result,
                          );
                        } catch (_) {
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not save your conflict preference.',
                                ),
                              ),
                            );
                          }
                        }
                      }
                    },
                  ),
                ),
              ],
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
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Attachment name: ${doc.pdfName}\n'
                      'Gmail uses this PDF name even when the saved file has a numbered name.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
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
