import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Paste the full AI prompt between the triple quotes. An empty prompt hides Copy.
const aiPrompt = r"""
""";

Future<bool> showWelcome(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        icon: const Icon(Icons.description_outlined, size: 36),
        title: const Text('Welcome to MyCvCode'),
        content: const Text(
          'Turn your resume into a PDF and prepare a Gmail draft without retyping the same details for every application.\n\n'
          'Start with a prompt in any AI assistant. Ask it for a LaTeX resume tailored to the job, then paste the code here. You can edit, preview and name your CV before downloading it.\n\n'
          'You decide when to send the email.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Skip'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Show me how'),
          ),
        ],
      ),
    ) ??
    false;

enum GuideStep {
  prompt(
    Icons.auto_awesome_outlined,
    'Start with an AI prompt',
    'Give your AI assistant the job description and your experience. Ask for one complete pdfLaTeX document. Check the facts, then copy the code without the surrounding backticks.',
  ),
  paste(
    Icons.content_paste_rounded,
    'Paste and edit',
    'Tap Paste to replace the sample. Edit the code here. Set the download name on line 1 using the example below.',
  ),
  selection(
    Icons.select_all,
    'Select and move through lines',
    'Long press LaTeX text to select it. The controls on the right let you move the selection end one line up or down, enter a line number to select through that line, copy the selection, or cut it. Use the line number control when you need to select a large block quickly.',
  ),
  generate(
    Icons.picture_as_pdf_outlined,
    'Generate and preview',
    'Tap Generate to send the LaTeX to latex.ytotech.com for compilation. Remove sensitive details first. Review the PDF, then return to Editor for changes.',
  ),
  download(
    Icons.download_rounded,
    'Download or draft an email',
    'Tap Download when the preview looks right. If your code includes a complete % GMAIL: ON block, check Open Gmail draft to edit the message. Review the attachment in Gmail and tap Send yourself.',
  );

  const GuideStep(this.icon, this.title, this.description);
  final IconData icon;
  final String title;
  final String description;
}

class WorkflowGuide extends StatefulWidget {
  const WorkflowGuide({super.key, required this.onStep});
  final ValueChanged<GuideStep> onStep;

  @override
  State<WorkflowGuide> createState() => _WorkflowGuideState();
}

class _WorkflowGuideState extends State<WorkflowGuide> {
  int index = 0;
  String copyLabel = 'Copy prompt';

  void move(int next) {
    setState(() => index = next);
    widget.onStep(GuideStep.values[next]);
  }

  Future<void> copyPrompt() async {
    try {
      await Clipboard.setData(ClipboardData(text: aiPrompt.trim()));
      if (mounted) setState(() => copyLabel = 'Prompt copied');
    } on PlatformException {
      if (mounted) setState(() => copyLabel = 'Copy failed · Retry');
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = GuideStep.values[index];
    final last = step == GuideStep.values.last;
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: ValueKey(step),
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(step.icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Text('Step ${index + 1} of ${GuideStep.values.length}'),
                const Spacer(),
                IconButton(
                  tooltip: 'Close guide',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            LinearProgressIndicator(
              value: (index + 1) / GuideStep.values.length,
            ),
            const SizedBox(height: 18),
            Semantics(
              liveRegion: true,
              child: Text(step.title, style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 8),
            Text(step.description, style: theme.textTheme.bodyLarge),
            if (step == GuideStep.prompt && aiPrompt.trim().isNotEmpty)
              OutlinedButton.icon(
                onPressed: copyPrompt,
                icon: const Icon(Icons.copy),
                label: Text(copyLabel),
              ),
            if (step == GuideStep.paste)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: SelectableText(
                  '% PDFNAME: My_Resume.pdf',
                  style: TextStyle(fontFamily: 'monospace'),
                ),
              ),
            if (step == GuideStep.download)
              const ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text('Gmail example'),
                children: [
                  Text(
                    r'Ask your AI to add this after \end{document}. Replace the example address before sending.',
                  ),
                  SizedBox(height: 8),
                  SelectableText(
                    '% GMAIL: ON\n'
                    '% gmail_id: jobs@example.com\n'
                    '% subject: Job application\n'
                    '% body: Please find my CV attached.\n'
                    '% END',
                    style: TextStyle(fontFamily: 'monospace'),
                  ),
                ],
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (index > 0)
                  TextButton(
                    onPressed: () => move(index - 1),
                    child: const Text('Back'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: last
                      ? () => Navigator.pop(context)
                      : () => move(index + 1),
                  child: Text(last ? 'Got it' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
