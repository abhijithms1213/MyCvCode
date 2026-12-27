import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mycvcode/pages/resume_prompt_ui.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'compiler.dart';
import 'gmail.dart';
import 'download_dialog.dart';
import 'resume_document.dart';
import 'line_numbers.dart';
import 'editor_scroll_controller.dart';
import 'latex_sections.dart';
import 'saved_pdfs.dart';
import 'zoomable_pdf_pages.dart';
import 'settings.dart';
import 'workflow_guide.dart';

// Set to true while testing the first-launch workflow guide.
const bool showWorkflowGuideForTesting = false;

const _themeKey = 'darkMode';
const _seed = Color(0xff126854);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  bool? saved;
  try {
    saved = await SharedPreferencesAsync().getBool(_themeKey);
  } catch (error) {
    debugPrint('Unable to load theme: $error');
  }
  runApp(ResumeApp(initialDark: saved));
}

class ResumeApp extends StatefulWidget {
  const ResumeApp({super.key, this.initialDark});
  final bool? initialDark;

  @override
  State<ResumeApp> createState() => _ResumeAppState();
}

class _ResumeAppState extends State<ResumeApp> {
  late bool? dark = widget.initialDark;
  final messenger = GlobalKey<ScaffoldMessengerState>();

  Future<void> changeTheme(bool value) async {
    setState(() => dark = value);
    try {
      await SharedPreferencesAsync().setBool(_themeKey, value);
    } catch (_) {
      messenger.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Could not save the theme for next time.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'My CvCode',
    scaffoldMessengerKey: messenger,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: _seed,
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 64),
      ),
    ),
    darkTheme: ThemeData(
      colorSchemeSeed: _seed,
      brightness: Brightness.dark,
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        insetPadding: EdgeInsets.fromLTRB(16, 0, 16, 64),
      ),
    ),
    themeMode: dark == null
        ? ThemeMode.system
        : dark!
        ? ThemeMode.dark
        : ThemeMode.light,
    home: Studio(onThemeChanged: changeTheme),
  );
}

class SourceController extends TextEditingController {
  static final tokens = RegExp(r'\\[a-zA-Z]+|\\.|%[^\n]*|[{}]');
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: true,
      );
    }
    final colors = Theme.of(context).colorScheme;
    final spans = <TextSpan>[];
    var start = 0;
    for (final match in tokens.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(start, match.start)));
      final token = match[0]!;
      spans.add(
        TextSpan(
          text: token,
          style: TextStyle(
            color: token.startsWith('%')
                ? colors.onSurfaceVariant
                : token.length == 1
                ? colors.tertiary
                : colors.primary,
          ),
        ),
      );
      start = match.end;
    }
    spans.add(TextSpan(text: text.substring(start)));
    return TextSpan(style: style, children: spans);
  }
}

class Studio extends StatefulWidget {
  const Studio({super.key, required this.onThemeChanged});
  final ValueChanged<bool> onThemeChanged;
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> with SingleTickerProviderStateMixin {
  static const mockPrompts = [
    (
      'Tailor a Resume',
      'Create a clean one-page LaTeX resume tailored to this job description. Use only the experience and skills I provide, and keep every fact accurate.',
    ),
    (
      'Rewrite the Summary',
      'Rewrite my professional summary for this role using concise, measurable achievements. Return only the LaTeX section.',
    ),
    (
      'Improve Experience Bullets',
      'Improve the wording of my work experience bullets for ATS systems. Keep the original meaning and do not invent technologies or results.',
    ),
    (
      'Organize Technical Skills',
      'Create a Technical Skills section for this job using my existing skills. Group them clearly and include only skills I actually know.',
    ),
    (
      'Reorder Resume Sections',
      'Reorder my resume sections for this job and explain the priority briefly. Then return the complete pdfLaTeX document.',
    ),
    (
      'Review and Fix LaTeX',
      'Review this LaTeX resume for grammar, layout, missing details, and compile errors. Return corrected complete pdfLaTeX code.',
    ),
  ];
  late final generateHighlight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final source = SourceController();
  final editorFrame = GlobalKey();
  final editorScroll = EditorScrollController();
  final focus = FocusNode();
  final history = UndoHistoryController();
  String sample = '', compiled = '';
  ResumeDocument? confirmedDraft;
  Uint8List? pdf;
  bool busy = false, preview = false, downloading = false;
  String pdfName = 'resume.pdf';
  GuideStep? guideStep;
  bool get dirty => source.text != compiled;

  @override
  void initState() {
    super.initState();
    loadExample();
  }

  Future<void> loadExample() async {
    sample = await rootBundle.loadString('assets/resume.tex');
    final data = await rootBundle.load('assets/resume.pdf');
    if (!mounted) return;
    setState(() {
      compiled = sample;
      source.value = TextEditingValue(
        text: sample,
        selection: const TextSelection.collapsed(offset: 0),
      );
      pdf = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    });
    await welcomeIfNeeded();
  }

  Future<void> welcomeIfNeeded() async {
    const key = 'workflowGuideSeen';
    final preferences = SharedPreferencesAsync();
    try {
      if (!showWorkflowGuideForTesting &&
          await preferences.getBool(key) == true) {
        return;
      }
    } catch (error) {
      debugPrint('Unable to read guide preference: $error');
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final start = await showWelcome(context);
    if (!mounted) return;
    if (start) await runGuide();
    try {
      await preferences.setBool(key, true);
    } catch (error) {
      debugPrint('Unable to remember guide preference: $error');
    }
  }

  Future<void> runGuide() async {
    focus.unfocus();
    final originalTab = preview;
    void selectStep(GuideStep step) {
      if (!mounted) return;
      setState(() {
        guideStep = step;
        preview = step == GuideStep.download;
      });
    }

    selectStep(GuideStep.prompt);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      barrierColor: Colors.black26,
      builder: (_) => WorkflowGuide(onStep: selectStep),
    );
    if (mounted) {
      setState(() {
        guideStep = null;
        preview = originalTab;
      });
    }
  }

  Widget guideTarget(GuideStep step, Widget child) => DecoratedBox(
    position: DecorationPosition.foreground,
    decoration: ShapeDecoration(
      shape: StadiumBorder(
        side: guideStep == step
            ? const BorderSide(
                color: Color(0xffffb942),
                width: 3,
                strokeAlign: BorderSide.strokeAlignOutside,
              )
            : BorderSide.none,
      ),
    ),
    child: child,
  );

  @override
  void dispose() {
    generateHighlight.dispose();
    editorScroll.dispose();
    history.dispose();
    source.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<bool> confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  void applyHistory({required bool undo}) {
    if (undo) {
      history.undo();
    } else {
      history.redo();
    }
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          width: 88,
          backgroundColor: colors.inverseSurface.withValues(alpha: 0.6),
          elevation: 0,
          duration: const Duration(milliseconds: 500),
          padding: const EdgeInsets.symmetric(vertical: 6),
          shape: const StadiumBorder(),
          content: Text(
            undo ? 'Undo' : 'Redo',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void clearDocument() {
    generateHighlight.reset();
    setState(() {
      source.clear();
      preview = false;
    });
  }

  Future<void> copyLatex() async {
    await Clipboard.setData(ClipboardData(text: source.text));
    if (mounted) message('LaTeX code copied.');
  }

  Future<void> showPrompts() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Resume prompts'),
        content: SizedBox(
          width: 520,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: mockPrompts.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 4, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mockPrompts[index].$1,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Text(mockPrompts[index].$2),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copy prompt',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: mockPrompts[index].$2),
                        );
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            const SnackBar(content: Text('Prompt copied.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_outlined),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> pasteDocument() async {
    focus.unfocus();
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } on PlatformException {
      if (mounted) {
        message('Clipboard unavailable. Long-press in the editor to paste.');
      }
      return;
    }
    if (!mounted || busy) return;
    if (text == null || text.trim().isEmpty) {
      message('Copy your LaTeX code first.');
      return;
    }
    final previous = source.value;
    final selection = previous.selection;
    final replaceSelection =
        selection.isValid && !selection.isCollapsed && selection.start >= 0;
    final document = replaceSelection
        ? previous.text.replaceRange(selection.start, selection.end, text)
        : text;
    final caretOffset = replaceSelection ? selection.start + text.length : 0;
    setState(() {
      source.value = TextEditingValue(
        text: document,
        selection: TextSelection.collapsed(offset: caretOffset),
      );
      preview = false;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            replaceSelection
                ? 'Selected code replaced.'
                : previous.text.isEmpty
                ? 'Code pasted.'
                : 'Previous code replaced.',
          ),
          duration: const Duration(seconds: 3),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              generateHighlight.reset();
              setState(() {
                source.value = previous;
                preview = false;
              });
            },
          ),
        ),
      );
    if (!MediaQuery.disableAnimationsOf(context)) {
      generateHighlight.forward(from: 0);
    }
  }

  void showPdf() {
    focus.unfocus();
    setState(() => preview = true);
  }

  List<int> get lineStarts => [
    0,
    for (final match in RegExp('\n').allMatches(source.text)) match.end,
  ];

  int selectionLine(List<int> starts, int offset) =>
      starts.lastIndexWhere((start) => start <= offset);

  void extendSelectionToLine(int line, {bool wholeLine = false}) {
    final selection = source.selection;
    if (!selection.isValid || busy) return;
    final starts = lineStarts;
    final target = (line - 1).clamp(0, starts.length - 1);
    final current = selectionLine(starts, selection.extentOffset);
    final column = selection.extentOffset - starts[current];
    final end = target + 1 < starts.length
        ? starts[target + 1] - 1
        : source.text.length;
    final offset = wholeLine
        ? (starts[target] < selection.baseOffset ? starts[target] : end)
        : (starts[target] + column).clamp(starts[target], end);
    editorScroll.selecting = false;
    source.selection = TextSelection(
      baseOffset: selection.baseOffset,
      extentOffset: offset,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) revealEditorOffset(offset);
    });
  }

  Future<void> selectThroughLine() async {
    final count = lineStarts.length;
    var input = '';
    String? error;
    final line = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Select through line'),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (value) => input = value,
            decoration: InputDecoration(
              labelText: 'Line number (1–$count)',
              errorText: error,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final number = int.tryParse(input);
                if (number == null || number < 1 || number > count) {
                  update(() => error = 'Enter a line from 1 to $count.');
                  return;
                }
                Navigator.pop(context, number);
              },
              child: const Text('Select'),
            ),
          ],
        ),
      ),
    );
    if (mounted && line != null) extendSelectionToLine(line, wholeLine: true);
  }

  Widget selectionControls() => ValueListenableBuilder<TextEditingValue>(
    valueListenable: source,
    builder: (context, value, _) {
      final active =
          value.selection.isValid && !value.selection.isCollapsed && !busy;
      if (!active) return const SizedBox(width: 56);
      final line = selectionLine(lineStarts, value.selection.extentOffset) + 1;
      return guideTarget(
        GuideStep.selection,
        SizedBox(
          width: 56,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    maximumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  tooltip: 'Move selection end one line up',
                  onPressed: line > 1
                      ? () => extendSelectionToLine(line - 1)
                      : null,
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    maximumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  tooltip: 'Select through line number',
                  onPressed: selectThroughLine,
                  icon: const Icon(Icons.pin_outlined),
                ),
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    maximumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  tooltip: 'Move selection end one line down',
                  onPressed: line < lineStarts.length
                      ? () => extendSelectionToLine(line + 1)
                      : null,
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    maximumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  tooltip: 'Copy selected text',
                  onPressed: () async {
                    final selected = value.text.substring(
                      value.selection.start,
                      value.selection.end,
                    );
                    await Clipboard.setData(ClipboardData(text: selected));
                    if (mounted) message('Selected code copied.');
                  },
                  icon: const Icon(Icons.copy_outlined),
                ),
                IconButton(
                  style: IconButton.styleFrom(
                    minimumSize: const Size(40, 36),
                    maximumSize: const Size(40, 36),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                  tooltip: 'Cut selected text',
                  onPressed: () async {
                    final selected = value.text.substring(
                      value.selection.start,
                      value.selection.end,
                    );
                    await Clipboard.setData(ClipboardData(text: selected));
                    final start = value.selection.start;
                    source.value = value.copyWith(
                      text: value.text.replaceRange(
                        start,
                        value.selection.end,
                        '',
                      ),
                      selection: TextSelection.collapsed(offset: start),
                      composing: TextRange.empty,
                    );
                    if (mounted) message('Selected code cut.');
                  },
                  icon: const Icon(Icons.content_cut_outlined),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  void jumpToLine(int offset) {
    editorScroll.selecting = false;
    source.selection = TextSelection.collapsed(offset: offset);
    revealEditorOffset(offset);
  }

  void revealEditorOffset(int offset) {
    if (!editorScroll.hasClients) return;
    final position = editorScroll.position;
    final top = LineNumbers.caretTop(editorFrame, offset);
    if (top == null) return;
    editorScroll.jumpTo(
      (position.pixels + top - 4)
          .clamp(position.minScrollExtent, position.maxScrollExtent)
          .toDouble(),
    );
  }

  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Widget _saveOptionCard(
    BuildContext context, {
    required String title,
    required String description,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected
              ? scheme.secondaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$title\n',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(text: description),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> saveResume(
    String name,
    Uint8List bytes, {
    String? choice,
    String? existingId,
    String? backupName,
    String? preferredChoice,
  }) async {
    const channel = MethodChannel('mycvcode/downloads');
    try {
      final saved = await channel.invokeMethod<String>('save', {
        'filename': name,
        'pdf': bytes,
        'choice': choice,
        'existingId': existingId,
        'backupName': backupName,
      });
      if (mounted) message('Saved to Downloads/MyCvCode/${saved ?? name}');
      return true;
    } on PlatformException catch (error) {
      if (!mounted) return false;
      if (error.code == 'name_conflict' && error.details is Map) {
        final details = error.details as Map;
        final id = details['id'] as String;
        final nextName = details['backupName'] as String;
        if (preferredChoice != null && choice == null) {
          if (preferredChoice == 'numbered') {
            return saveResume(
              nextName,
              bytes,
              preferredChoice: preferredChoice,
            );
          }
          return saveResume(
            name,
            bytes,
            choice: preferredChoice,
            existingId: id,
            backupName: nextName,
            preferredChoice: preferredChoice,
          );
        }
        String? selectedChoice;
        final decision = await showDialog<String>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (context, updateDialog) => AlertDialog(
              scrollable: true,
              title: const Text('PDF already exists'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'A PDF named $name is already saved.',
                            style: TextStyle(
                              color: Theme.of(
                                context,
                              ).colorScheme.onErrorContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Choose an option carefully:',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  _saveOptionCard(
                    context,
                    title: 'Overwrite',
                    description: 'Replaces the existing PDF permanently.',
                    selected: selectedChoice == 'overwrite',
                    onTap: () =>
                        updateDialog(() => selectedChoice = 'overwrite'),
                  ),
                  const SizedBox(height: 8),
                  _saveOptionCard(
                    context,
                    title: 'Keep both',
                    description: 'Keeps the existing PDF with a numbered name.',
                    selected: selectedChoice == 'swap',
                    onTap: () => updateDialog(() => selectedChoice = 'swap'),
                  ),
                  const SizedBox(height: 8),
                  _saveOptionCard(
                    context,
                    title: 'Save as numbered',
                    description:
                        'Keeps the existing PDF unchanged and saves this PDF with a numbered name.',
                    selected: selectedChoice == 'numbered',
                    onTap: () =>
                        updateDialog(() => selectedChoice = 'numbered'),
                  ),
                  if (selectedChoice != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'After Done\n',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            TextSpan(
                              text: selectedChoice == 'overwrite'
                                  ? 'The existing PDF will be replaced permanently.\n\nNew file: $name'
                                  : selectedChoice == 'swap'
                                  ? 'The existing PDF will become $nextName.\n\nNew file: $name'
                                  : 'The existing PDF will stay unchanged.\n\nNew file: $nextName',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () async {
                    try {
                      await channel.invokeMethod<void>('open', {'id': id});
                    } on PlatformException catch (e) {
                      if (!dialogContext.mounted) return;
                      await showDialog<void>(
                        context: dialogContext,
                        builder: (context) => AlertDialog(
                          content: Text(e.message ?? 'Could not open the PDF.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('OK'),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                  child: const Text('View existing PDF'),
                ),
                FilledButton(
                  onPressed: selectedChoice == null
                      ? null
                      : () => Navigator.pop(dialogContext, selectedChoice),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        );
        if (!mounted || decision == null) return false;
        if (decision == 'numbered') {
          return saveResume(nextName, bytes);
        }
        return saveResume(
          name,
          bytes,
          choice: decision,
          existingId: id,
          backupName: nextName,
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.code == 'permission'
                ? 'Allow storage access to save in Downloads/MyCvCode.'
                : 'Could not save in Downloads/MyCvCode. Your PDF is ready to share.',
          ),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () =>
                saveResume(name, bytes, preferredChoice: preferredChoice),
          ),
        ),
      );
    } on MissingPluginException {
      if (mounted) {
        message('Android saving unavailable. Your PDF is ready to share.');
      }
    }
    return false;
  }

  Future<void> generate() async {
    generateHighlight.reset();
    focus.unfocus();
    final input = source.text;
    final doc = parseResume(input);
    if (doc.latex.isEmpty) {
      message('Paste a complete LaTeX document first.');
      return;
    }
    final upload = pdf == null || parseResume(compiled).latex != doc.latex;
    setState(() => busy = true);
    try {
      final bytes = upload ? await compileLatex(doc.latex) : pdf!;
      if (!mounted) return;
      pdf = bytes;
      pdfName = doc.pdfName;
      if (compiled != input) confirmedDraft = null;
      compiled = input;
      showPdf();
    } on FormatException catch (e) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Compilation failed'),
            content: SingleChildScrollView(
              child: SelectableText(
                e.message,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(
                      text:
                          'MyCvCode LaTeX compilation issue\n\n'
                          'Compiler error:\n${e.message}\n\n'
                          'LaTeX source:\n$input',
                    ),
                  );
                  if (ctx.mounted) {
                    Navigator.pop(ctx);
                    message('Issue and LaTeX code copied.');
                  }
                },
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copy issue with code'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Back to editor'),
              ),
            ],
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        message(
          'Could not reach the compiler. Check your connection and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> download() async {
    final bytes = pdf;
    if (dirty || busy || downloading || bytes == null) return;
    final choice = await showDownloadDialog(
      context,
      confirmedDraft ?? parseResume(compiled),
      android: android,
    );
    if (!mounted || choice == null || dirty || pdf != bytes) return;
    final doc = choice.document;
    final compose = choice.compose;
    if (compose) confirmedDraft = doc;
    setState(() => downloading = true);
    try {
      if (android) {
        if (!await saveResume(
              doc.pdfName,
              bytes,
              preferredChoice: choice.conflictChoice,
            ) ||
            !mounted) {
          return;
        }
      } else if (!compose) {
        await save();
      }
      if (compose) {
        try {
          await openGmail(doc, bytes);
        } on PlatformException catch (e) {
          if (mounted && e.code != 'cancelled') {
            message(
              e.code == 'attachment'
                  ? 'Could not prepare the attachment. Your PDF is ready to share.'
                  : 'Could not open Gmail. Check that Gmail is installed. Your PDF is ready.',
            );
          }
        } on MissingPluginException {
          if (mounted) {
            message('Gmail integration unavailable. Your PDF is ready.');
          }
        }
      }
    } finally {
      if (mounted) setState(() => downloading = false);
    }
  }

  Future<void> save() async {
    try {
      if (!kIsWeb &&
          [
            TargetPlatform.android,
            TargetPlatform.iOS,
          ].contains(defaultTargetPlatform)) {
        await Printing.sharePdf(bytes: pdf!, filename: pdfName);
      } else {
        final path = await FileSaver.instance.saveFile(
          name: pdfName.substring(0, pdfName.length - 4),
          bytes: pdf!,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
        );
        if (mounted) message(kIsWeb ? 'Download started' : 'Saved to $path');
      }
    } catch (_) {
      if (mounted) message('Could not save PDF. Check file permissions.');
    }
  }

  ColorScheme get colors => Theme.of(context).colorScheme;

  Widget editor() => ColoredBox(
    color: colors.surface,
    child: Column(
      children: [
        Container(
          height: 52,
          color: colors.surfaceContainerHigh,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              guideTarget(
                GuideStep.paste,
                FilledButton.icon(
                  onPressed: busy ? null : pasteDocument,
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Paste'),
                  style:
                      FilledButton.styleFrom(
                        foregroundColor: colors.onPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        elevation: busy ? 0 : 3,
                        shadowColor: colors.primary.withValues(alpha: 0.45),
                      ).copyWith(
                        backgroundBuilder: (context, states, child) {
                          if (states.contains(WidgetState.disabled)) {
                            return child!;
                          }
                          return Ink(
                            decoration: ShapeDecoration(
                              shape: const StadiumBorder(),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  colors.primary,
                                  Color.lerp(
                                    colors.primary,
                                    colors.tertiary,
                                    0.7,
                                  )!,
                                ],
                              ),
                            ),
                            child: child,
                          );
                        },
                      ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filledTonal(
                tooltip: 'Copy all LaTeX',
                onPressed: busy || source.text.isEmpty ? null : copyLatex,
                icon: const Icon(Icons.copy_outlined, size: 22),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                tooltip: 'Clear all LaTeX',
                onPressed: busy || source.text.isEmpty ? null : clearDocument,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xffc62828),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 22),
              ),
              const Spacer(),
              ValueListenableBuilder<UndoHistoryValue>(
                valueListenable: history,
                builder: (context, state, child) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Undo',
                      color: colors.onSurface,
                      disabledColor: colors.onSurface.withValues(alpha: 0.38),
                      onPressed: !busy && state.canUndo
                          ? () => applyHistory(undo: true)
                          : null,
                      icon: Icon(Icons.undo),
                    ),
                    IconButton(
                      tooltip: 'Redo',
                      color: colors.onSurface,
                      disabledColor: colors.onSurface.withValues(alpha: 0.38),
                      onPressed: !busy && state.canRedo
                          ? () => applyHistory(undo: false)
                          : null,
                      icon: Icon(Icons.redo),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ColoredBox(
            color: colors.surfaceContainerHigh,
            child: Row(
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'texFile',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const VerticalDivider(width: 1, indent: 8, endIndent: 8),
                Expanded(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    children: [
                      if (gmailStart(source.text) case final gmail?)
                        navigationTile(
                          'Gmail start · ${gmail.enabled ? "ON" : "OFF"}',
                          Icons.mail_outline,
                          gmail.offset,
                        ),
                      for (final section in latexCommentSections(source.text))
                        navigationTile(
                          section.title,
                          Icons.subject,
                          section.offset,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Material(
          color: colors.surfaceContainer,
          child: InkWell(
            onTap: () => jumpToLine(0),
            child: SizedBox(
              height: 34,
              child: Row(
                children: [
                  SizedBox(
                    width: 48,
                    child: Center(
                      child: Text(
                        '1',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: source,
                      builder: (context, value, _) => SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Text(
                          value.text.split('\n').first,
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            color: colors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.push_pin_outlined,
                      size: 14,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: CustomPaint(
                  key: editorFrame,
                  foregroundPainter: LineNumbers(
                    editorFrame,
                    source,
                    editorScroll,
                    colors.onSurfaceVariant,
                  ),
                  child: Listener(
                    onPointerMove: (_) {
                      editorScroll.selecting = !source.selection.isCollapsed;
                    },
                    onPointerUp: (_) => editorScroll.selecting = false,
                    onPointerCancel: (_) => editorScroll.selecting = false,
                    child: TextField(
                      scrollController: editorScroll,
                      controller: source,
                      undoController: history,
                      focusNode: focus,
                      readOnly: busy,
                      expands: true,
                      maxLines: null,
                      minLines: null,
                      onChanged: (_) => setState(() {}),
                      autocorrect: false,
                      enableSuggestions: false,
                      smartQuotesType: SmartQuotesType.disabled,
                      smartDashesType: SmartDashesType.disabled,
                      textAlignVertical: TextAlignVertical.top,
                      cursorColor: colors.primary,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        height: 1.6,
                        color: colors.onSurface,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.fromLTRB(48, 12, 12, 12),
                        hintText: 'Paste your LaTeX document here',
                      ),
                    ),
                  ),
                ),
              ),
              selectionControls(),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              Text('pdfLaTeX', style: TextStyle(color: colors.primary)),
              const Spacer(),
              if (android) ...[
                ActionChip(
                  avatar: Icon(
                    Icons.folder_open,
                    size: 18,
                    color: colors.primary,
                  ),
                  label: const Text('Saved PDFs'),
                  backgroundColor: colors.secondaryContainer,
                  side: BorderSide(color: colors.outlineVariant),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const SavedPdfs()),
                  ),
                ),
                const Spacer(),
              ],
              Text(
                '${source.text.split('\n').length} lines',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget navigationTile(String label, IconData icon, int offset) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
    child: ActionChip(
      avatar: Icon(icon, size: 16),
      label: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 230),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      tooltip: label,
      onPressed: () => jumpToLine(offset),
    ),
  );

  Widget output() => ColoredBox(
    color: colors.surfaceContainerHighest,
    child: PdfPreview.builder(
      key: ObjectKey(pdf),
      pdfFileName: pdfName,
      build: (_) => pdf!,
      useActions: false,
      canDebug: false,
      pagesBuilder: (context, pages) =>
          ZoomablePdfPages(key: ObjectKey(pdf), pages: pages),
      dpi: 200,
      previewPageMargin: const EdgeInsets.all(8),
      scrollViewDecoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      onError: (_, _) => const Center(
        child: Text('Preview unavailable. Save the PDF to open it.'),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 800 && size.shortestSide >= 600;
    final compact =
        MediaQuery.viewInsetsOf(context).bottom > 0 &&
        MediaQuery.sizeOf(context).height < 550;
    return Scaffold(
      backgroundColor: colors.surface,
      body: SafeArea(
        child: pdf == null
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                fit: StackFit.expand,
                children: [
                  Column(
                    children: [
                      if (!compact)
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: wide ? 24 : 8,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              if (wide || !preview)
                                Tooltip(
                                  message: 'Dark mode',
                                  child: Switch(
                                    value: colors.brightness == Brightness.dark,
                                    onChanged: widget.onThemeChanged,
                                    thumbIcon: WidgetStateProperty.resolveWith(
                                      (states) => Icon(
                                        states.contains(WidgetState.selected)
                                            ? Icons.dark_mode
                                            : Icons.light_mode,
                                      ),
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  size.width < 390 ? 'CV' : 'MyCvCode',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: colors.onSurface,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Settings',
                                icon: const Icon(Icons.settings_outlined),
                                onPressed: () async {
                                  focus.unfocus();
                                  final replay = await Navigator.of(context)
                                      .push<bool>(
                                        MaterialPageRoute<bool>(
                                          builder: (_) => SettingsScreen(
                                            onThemeChanged:
                                                widget.onThemeChanged,
                                          ),
                                        ),
                                      );
                                  if (mounted && replay == true) {
                                    await runGuide();
                                  }
                                },
                              ),
                              if (android && (wide || preview) && !dirty)
                                IconButton(
                                  tooltip: 'Share PDF',
                                  onPressed: busy || downloading ? null : save,
                                  icon: Icon(Icons.share),
                                ),
                              if (wide ||
                                  (preview &&
                                      (!dirty ||
                                          guideStep == GuideStep.download)))
                                guideTarget(
                                  GuideStep.download,
                                  FilledButton.icon(
                                    onPressed: busy || downloading || dirty
                                        ? null
                                        : download,
                                    icon: Icon(Icons.download),
                                    label: Text(
                                      downloading ? 'Saving…' : 'Download',
                                    ),
                                  ),
                                ),
                              if (wide) const SizedBox(width: 8),
                              if (wide ||
                                  !preview ||
                                  (dirty && guideStep != GuideStep.download))
                                guideTarget(
                                  GuideStep.generate,
                                  AnimatedBuilder(
                                    animation: generateHighlight,
                                    builder: (context, child) {
                                      if (!generateHighlight.isAnimating) {
                                        return child!;
                                      }
                                      final center =
                                          (generateHighlight.value * 2 % 1) *
                                              3 -
                                          1.5;
                                      return ShaderMask(
                                        blendMode: BlendMode.srcATop,
                                        shaderCallback: (bounds) =>
                                            LinearGradient(
                                              begin: Alignment(
                                                center - 0.45,
                                                -0.2,
                                              ),
                                              end: Alignment(
                                                center + 0.45,
                                                0.2,
                                              ),
                                              colors: const [
                                                Colors.transparent,
                                                Colors.white38,
                                                Colors.transparent,
                                              ],
                                            ).createShader(bounds),
                                        child: child,
                                      );
                                    },
                                    child: FilledButton.icon(
                                      onPressed: busy || downloading
                                          ? null
                                          : generate,
                                      icon: busy
                                          ? const SizedBox.square(
                                              dimension: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Icon(Icons.play_arrow),
                                      label: Text(
                                        busy
                                            ? 'Compiling'
                                            : wide
                                            ? 'Generate PDF'
                                            : 'Generate',
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (!wide && !compact)
                        Row(
                          children: [
                            for (final tab in [false, true])
                              Expanded(
                                child: TextButton(
                                  onPressed: () {
                                    focus.unfocus();
                                    setState(() => preview = tab);
                                  },
                                  style: TextButton.styleFrom(
                                    backgroundColor: tab == preview
                                        ? colors.secondaryContainer
                                        : null,
                                    shape: const RoundedRectangleBorder(),
                                  ),
                                  child: Text(tab ? 'PDF preview' : 'Editor'),
                                ),
                              ),
                          ],
                        ),
                      Expanded(
                        child: wide
                            ? Row(
                                children: [
                                  Expanded(child: editor()),
                                  Expanded(child: output()),
                                ],
                              )
                            : IndexedStack(
                                index: preview ? 1 : 0,
                                children: [editor(), output()],
                              ),
                      ),
                    ],
                  ),
                  PositionedDirectional(
                    end: 16,
                    bottom: 72,
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: source,
                      builder: (context, value, button) {
                        final selection = value.selection;
                        return Visibility(
                          visible: !selection.isValid || selection.isCollapsed,
                          child: button!,
                        );
                      },
                      child: FloatingActionButton(
                        // onPressed: showPrompts,
                        onPressed: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ResumePromptsScreen(),
                            ),
                          );
                        },

                        tooltip: 'Resume prompts',
                        child: const Icon(Icons.auto_awesome),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
