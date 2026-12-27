import 'package:flutter/material.dart';

class ResumePromptSheet extends StatefulWidget {
  final String title;
  final String description;
  final String instruction;
  final String prompt;
  final String stepLabel;
  final IconData icon;
  final bool isCompleted;
  final bool showCompleteButton;

  final Future<void> Function(String) onCopy;
  final Future<void> Function() onOpenChatGPT;

  const ResumePromptSheet({
    super.key,
    required this.title,
    required this.description,
    required this.instruction,
    required this.prompt,
    required this.stepLabel,
    required this.icon,
    required this.onCopy,
    required this.onOpenChatGPT,
    this.isCompleted = false,
    this.showCompleteButton = true,
  });

  @override
  State<ResumePromptSheet> createState() => _ResumePromptSheetState();
}

class _ResumePromptSheetState extends State<ResumePromptSheet> {
  bool _expanded = false;
  bool _copied = false;

  bool get _hasPrompt => widget.prompt.trim().isNotEmpty;

  bool get _isLongPrompt => widget.prompt.length > 300;

  Future<void> _copy() async {
    await widget.onCopy(widget.prompt);

    if (!mounted) return;

    setState(() {
      _copied = true;
    });
  }

  Future<void> _copyAndOpen() async {
    await _copy();

    if (!mounted) return;

    await widget.onOpenChatGPT();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            widget.icon,
                            color: colors.onPrimaryContainer,
                            size: 26,
                          ),
                        ),

                        const Spacer(),

                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    Text(
                      widget.stepLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.primary,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      widget.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      widget.description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text('What to do', style: theme.textTheme.titleSmall),

                    const SizedBox(height: 8),

                    Text(
                      widget.instruction.trim(),
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.6),
                    ),

                    if (_hasPrompt) ...[
                      const SizedBox(height: 24),
                      _buildPromptPreview(theme),
                    ],

                    if (widget.isCompleted) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 18,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'You have completed this step.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const Divider(height: 1),

            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
              child: Column(
                children: [
                  if (_hasPrompt) ...[
                    FilledButton.icon(
                      onPressed: _copyAndOpen,
                      icon: const Icon(Icons.auto_awesome),
                      label: const Text('Copy & Open ChatGPT'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),

                    const SizedBox(height: 8),

                    OutlinedButton.icon(
                      onPressed: _copy,
                      icon: Icon(_copied ? Icons.check : Icons.copy_outlined),
                      label: Text(
                        _copied ? 'Prompt copied' : 'Copy prompt only',
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ] else
                    FilledButton.icon(
                      onPressed: widget.onOpenChatGPT,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Open ChatGPT'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                      ),
                    ),

                  if (widget.showCompleteButton) ...[
                    const SizedBox(height: 8),

                    TextButton.icon(
                      onPressed: () => Navigator.pop(context, true),
                      icon: const Icon(Icons.check_circle_outline),
                      label: Text(
                        widget.isCompleted ? 'Done' : 'Mark as completed',
                      ),
                      style: TextButton.styleFrom(
                        minimumSize: const Size.fromHeight(44),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptPreview(ThemeData theme) {
    final colors = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(
              children: [
                Icon(Icons.terminal, size: 17, color: colors.onSurfaceVariant),

                const SizedBox(width: 8),

                Text('Prompt to use', style: theme.textTheme.labelLarge),

                const Spacer(),

                IconButton(
                  tooltip: 'Copy complete prompt',
                  onPressed: _copy,
                  icon: Icon(
                    _copied ? Icons.check : Icons.copy_outlined,
                    size: 18,
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: colors.outlineVariant),

          Padding(
            padding: const EdgeInsets.all(16),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              alignment: Alignment.topCenter,
              child: Text(
                widget.prompt.trim(),
                maxLines: _expanded || !_isLongPrompt ? null : 5,
                overflow: _expanded || !_isLongPrompt
                    ? TextOverflow.visible
                    : TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(height: 1.7),
              ),
            ),
          ),

          if (_isLongPrompt)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _expanded = !_expanded;
                  });
                },
                icon: Icon(
                  _expanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                ),
                label: Text(_expanded ? 'Show less' : 'View full prompt'),
              ),
            ),
        ],
      ),
    );
  }
}
