import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mycvcode/pages/prompt_bottom_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'resume_prompts_data.dart';

class ResumePromptsScreen extends StatefulWidget {
  const ResumePromptsScreen({super.key});

  @override
  State<ResumePromptsScreen> createState() => _ResumePromptsScreenState();
}

class _ResumePromptsScreenState extends State<ResumePromptsScreen> {
  static const String _storageKey = 'mycvcode_ai_setup_v1';

  final Set<int> _completedSteps = {};

  final List<IconData> _stepIcons = const [
    Icons.fact_check_outlined,
    Icons.person_outline,
    Icons.folder_outlined,
    Icons.code,
    Icons.description_outlined,
    Icons.settings_suggest_outlined,
  ];

  bool _loading = true;

  int get _totalSteps => ResumePromptsData.steps.length;

  bool get _isCompleted => _completedSteps.length == _totalSteps;

  double get _progress => _completedSteps.length / _totalSteps;

  int get _nextStep {
    for (int i = 0; i < _totalSteps; i++) {
      if (!_completedSteps.contains(i)) {
        return i;
      }
    }

    return -1;
  }

  @override
  void initState() {
    super.initState();
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();

    final saved = prefs.getStringList(_storageKey) ?? [];

    final completed = saved
        .map(int.tryParse)
        .whereType<int>()
        .where((index) => index >= 0 && index < _totalSteps);

    if (!mounted) return;

    setState(() {
      _completedSteps.addAll(completed);
      _loading = false;
    });
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setStringList(
      _storageKey,
      _completedSteps.map((e) => e.toString()).toList(),
    );
  }

  Future<void> _completeStep(int index) async {
    setState(() {
      _completedSteps.add(index);
    });

    await _saveProgress();
  }

  Future<void> _resetProgress() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.restart_alt),
        title: const Text('Reset AI setup?'),
        content: const Text(
          'This will clear your setup progress in MyCvCode. '
          'Your ChatGPT conversations and saved resumes '
          'will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _completedSteps.clear();
    });

    await _saveProgress();
  }

  Future<void> _copyPrompt(String prompt) async {
    await Clipboard.setData(ClipboardData(text: prompt.trim()));

    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Prompt copied to clipboard'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openChatGPT() async {
    try {
      final launched = await launchUrl(
        Uri.parse('https://chatgpt.com/'),
        mode: LaunchMode.externalApplication,
      );

      if (!launched) {
        throw Exception('Unable to open ChatGPT');
      }
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open ChatGPT')));
    }
  }

  Future<void> _showStep(int index) async {
    final step = ResumePromptsData.steps[index];

    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => ResumePromptSheet(
        title: step.title,
        description: step.description,
        instruction: step.instruction,
        prompt: step.prompt,
        stepLabel: 'STEP ${index + 1} OF $_totalSteps',
        icon: _stepIcons[index],
        isCompleted: _completedSteps.contains(index),
        showCompleteButton: true,
        onCopy: _copyPrompt,
        onOpenChatGPT: _openChatGPT,
      ),
    );

    if (completed == true && mounted) {
      await _completeStep(index);
    }
  }

  Future<void> _showResumePrompt({required bool jobSpecific}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (context) => ResumePromptSheet(
        title: jobSpecific ? 'Job-Specific Resume' : 'General Resume',
        description: jobSpecific
            ? 'Customize your resume for a specific job opportunity.'
            : 'Generate a professional resume using your existing profile.',
        instruction: jobSpecific
            ? 'Copy the prompt into your configured ChatGPT '
                  'project and provide the job description as '
                  'text or an image.'
            : 'Copy this prompt into your configured '
                  'ChatGPT project.',
        prompt: jobSpecific
            ? ResumePromptsData.jobSpecificPrompt
            : ResumePromptsData.generalResumePrompt,
        stepLabel: 'GENERATE RESUME',
        icon: jobSpecific ? Icons.work_outline : Icons.description_outlined,
        onCopy: _copyPrompt,
        onOpenChatGPT: _openChatGPT,
        showCompleteButton: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Build Cv Using Ai'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (value) {
              if (value == 'reset') {
                _resetProgress();
              }

              if (value == 'chatgpt') {
                _openChatGPT();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'chatgpt',
                child: ListTile(
                  leading: Icon(Icons.open_in_new),
                  title: Text('Open ChatGPT'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'reset',
                child: ListTile(
                  leading: Icon(Icons.restart_alt),
                  title: Text('Reset setup'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    _buildHeader(theme),
                    const SizedBox(height: 24),

                    if (_isCompleted) ...[
                      _buildResumeActions(theme),
                      const SizedBox(height: 28),
                    ],

                    Text(
                      _isCompleted
                          ? 'Setup instructions'
                          : 'Configuration steps',
                      style: theme.textTheme.titleMedium,
                    ),

                    const SizedBox(height: 12),

                    _buildSteps(theme),

                    if (!_isCompleted) ...[
                      const SizedBox(height: 28),
                      _buildResumeActions(theme),
                    ],

                    const SizedBox(height: 24),

                    _buildInformation(theme),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: _loading || _isCompleted
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FilledButton.icon(
                onPressed: _nextStep == -1 ? null : () => _showStep(_nextStep),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Continue setup'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              _isCompleted ? Icons.check_circle_outline : Icons.auto_awesome,
              size: 28,
              color: colors.onPrimaryContainer,
            ),
          ),

          const SizedBox(height: 16),

          Text(
            _isCompleted
                ? "You're ready to apply!"
                : 'Set up once.\nApply smarter.',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _isCompleted
                ? 'Generate personalized resumes for your '
                      'next job opportunity.'
                : 'Configure ChatGPT to generate personalized '
                      'ATS-friendly resumes compatible with MyCvCode.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 24),

          Row(
            children: [
              Text('Setup progress', style: theme.textTheme.labelLarge),
              const Spacer(),
              Text(
                '${_completedSteps.length} of $_totalSteps',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: colors.primary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 6,
              backgroundColor: colors.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSteps(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: List.generate(
          _totalSteps,
          (index) => Column(
            children: [
              _buildStepTile(index, theme),

              if (index != _totalSteps - 1)
                Divider(
                  height: 1,
                  indent: 70,
                  color: theme.colorScheme.outlineVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepTile(int index, ThemeData theme) {
    final step = ResumePromptsData.steps[index];
    final colors = theme.colorScheme;

    final completed = _completedSteps.contains(index);
    final isNext = index == _nextStep;

    return InkWell(
      onTap: () => _showStep(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: completed || isNext
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                completed ? Icons.check : _stepIcons[index],
                size: 21,
                color: completed || isNext
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
              ),
            ),

            const SizedBox(width: 14),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step ${index + 1}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isNext ? colors.primary : colors.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    step.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 4),

                  Text(
                    step.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 8),

            Icon(Icons.chevron_right, color: colors.onSurfaceVariant, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildResumeActions(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Generate resume', style: theme.textTheme.titleMedium),

        if (!_isCompleted) ...[
          const SizedBox(height: 4),
          Text(
            'Already configured ChatGPT? Start here.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],

        const SizedBox(height: 12),

        _buildActionTile(
          theme: theme,
          icon: Icons.work_outline,
          title: 'Job-Specific Resume',
          description: 'Tailor your resume to a job description.',
          onTap: () => _showResumePrompt(jobSpecific: true),
          onCopy: () => _copyPrompt(ResumePromptsData.jobSpecificPrompt),
        ),

        const SizedBox(height: 10),

        _buildActionTile(
          theme: theme,
          icon: Icons.description_outlined,
          title: 'General Resume',
          description: 'Create a professional ATS-friendly resume.',
          onTap: () => _showResumePrompt(jobSpecific: false),
          onCopy: () => _copyPrompt(ResumePromptsData.generalResumePrompt),
        ),
      ],
    );
  }

  Widget _buildActionTile({
    required ThemeData theme,
    required IconData icon,
    required String title,
    required String description,
    required VoidCallback onTap,
    required VoidCallback onCopy,
  }) {
    final colors = theme.colorScheme;

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 6, 16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: colors.onSecondaryContainer),
              ),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Copy prompt',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_outlined, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInformation(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 20,
            color: theme.colorScheme.onSurfaceVariant,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Text(
              'This is a one-time guided setup. Keep using '
              'the same ChatGPT project for future job '
              'applications. Setup progress is manually '
              'confirmed and stored on this device.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
