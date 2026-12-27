import 'package:flutter/material.dart';

Future<bool> showWelcome(BuildContext context) async {
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _WelcomeDialog(),
      ) ??
      false;
}

class _WelcomeDialog extends StatelessWidget {
  const _WelcomeDialog();

  static const _features = [
    (
      Icons.drive_file_rename_outline,
      'Automatic file naming',
      'Professional names, no manual renaming.',
    ),
    (
      Icons.folder_open_rounded,
      'Organized resumes',
      'All your resumes saved in one place.',
    ),
    (
      Icons.file_copy_rounded,
      'Easy corrections',
      'Update without creating duplicate files.',
    ),
    (
      Icons.mail_rounded,
      'Ready-to-send emails',
      'Pre-filled, with your resume attached.',
    ),
    (
      Icons.swap_horiz_rounded,
      'Less app switching',
      'Edit, preview and manage in one app.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Dialog(
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header and features scroll, buttons stay visible
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _header(theme, colors),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Column(
                        children: [
                          for (final (icon, title, text) in _features)
                            _WelcomeFeature(
                              icon: icon,
                              title: title,
                              description: text,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Actions
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Get started'),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(ThemeData theme, ColorScheme colors) {
    final on = colors.onPrimary;

    Widget circle(double size) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on.withValues(alpha: 0.08),
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primary, colors.tertiary],
        ),
      ),
      child: Stack(
        children: [
          // Soft background circles
          Positioned(top: -50, right: -40, child: circle(160)),
          Positioned(bottom: -60, left: -50, child: circle(150)),

          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  // Icon with halo
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: on.withValues(alpha: 0.15),
                    ),
                    child: CircleAvatar(
                      radius: 30,
                      backgroundColor: on,
                      backgroundImage: const AssetImage(
                        'assets/mycvcode_ico.png',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Welcome to MyCvCode',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: on,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Positioning pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: on.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: on.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      'Not another resume builder.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(color: on),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Headline
                  Text(
                    'Your job application\nworkflow, simplified.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: on,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'AI creates your resume. We take care of\n'
                    'the repetitive work that follows.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: on.withValues(alpha: 0.85),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Reusable welcome feature
class _WelcomeFeature extends StatelessWidget {
  const _WelcomeFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.primary,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: colors.onPrimary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Reusable welcome feature

// Onboarding steps
enum GuideStep {
  prompt(
    Icons.auto_awesome_outlined,
    'Set up ChatGPT',
    'Open Resume Prompts using the sparkle button. '
        'Follow the step-by-step instructions to set up ChatGPT '
        'with your professional details and resume format.',
    'You only need to do this once.',
  ),

  paste(
    Icons.content_paste_rounded,
    'Paste your resume',
    'Whenever you find a job, share its description with ChatGPT. '
        'Copy the resume code it generates and tap Paste in MyCvCode.',
    'Your professional filename is already included '
        'when you follow the provided prompts.',
  ),

  selection(
    Icons.edit_note_rounded,
    'Make quick changes',
    'Need to make a correction? Edit the code directly '
        'or copy it back to ChatGPT.\n\n'
        'Use the editing tools to select lines, copy, cut, '
        'undo or redo changes.',
    'Accidentally replaced your code? Simply tap Undo.',
  ),

  generate(
    Icons.picture_as_pdf_outlined,
    'Generate and preview',
    'Tap Generate to create your PDF. '
        'Check your resume in the preview and return to '
        'the editor if anything needs changing.',
    'Make corrections and regenerate your PDF anytime.',
  ),

  download(
    Icons.download_rounded,
    'Save and apply',
    'Tap Download to save your resume with its professional filename.\n\n'
        'If an application email is available, select Open Gmail draft '
        'to prepare your email with the resume attached.',
    'Review your email and tap Send',
  );

  const GuideStep(this.icon, this.title, this.description, this.note);

  final IconData icon;
  final String title;
  final String description;
  final String note;
}

// Workflow guide
class WorkflowGuide extends StatefulWidget {
  const WorkflowGuide({super.key, required this.onStep, this.onOpenPrompts});

  final ValueChanged<GuideStep> onStep;
  final VoidCallback? onOpenPrompts;

  @override
  State<WorkflowGuide> createState() => _WorkflowGuideState();
}

class _WorkflowGuideState extends State<WorkflowGuide> {
  int index = 0;

  void move(int next) {
    if (next < 0 || next >= GuideStep.values.length) return;

    setState(() => index = next);
    widget.onStep(GuideStep.values[next]);
  }

  @override
  Widget build(BuildContext context) {
    final step = GuideStep.values[index];
    final last = step == GuideStep.values.last;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: ValueKey(step),
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Text('Quick guide', style: theme.textTheme.titleSmall),
                const Spacer(),
                Text(
                  '${index + 1} of ${GuideStep.values.length}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Close guide',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),

            // Progress
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                minHeight: 4,
                value: (index + 1) / GuideStep.values.length,
              ),
            ),

            const SizedBox(height: 24),

            // Step icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                step.icon,
                size: 28,
                color: colors.onPrimaryContainer,
              ),
            ),

            const SizedBox(height: 18),

            // Workflow category
            Text(
              step == GuideStep.prompt
                  ? 'ONE-TIME SETUP'
                  : 'YOUR APPLICATION WORKFLOW',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),

            const SizedBox(height: 8),

            // Step title
            Semantics(
              liveRegion: true,
              child: Text(
                step.title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Step description
            Text(
              step.description,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
            ),

            const SizedBox(height: 18),

            // Helpful note
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 19,
                    color: colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      step.note,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Optional direct access to Resume Prompts
            if (step == GuideStep.prompt && widget.onOpenPrompts != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: widget.onOpenPrompts,
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: const Text('Open Resume Prompts'),
                ),
              ),
            ],

            const SizedBox(height: 26),

            // Navigation
            Row(
              children: [
                if (index > 0)
                  TextButton.icon(
                    onPressed: () => move(index - 1),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back'),
                  ),

                const Spacer(),

                FilledButton.icon(
                  onPressed: last
                      ? () => Navigator.pop(context)
                      : () => move(index + 1),
                  icon: Icon(
                    last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                    size: 18,
                  ),
                  label: Text(last ? 'Finish' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
