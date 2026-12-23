import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'compiler.dart';
import 'gmail.dart';
import 'download_dialog.dart';
import 'resume_document.dart';
import 'line_numbers.dart';
import 'settings.dart';
import 'workflow_guide.dart';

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
    theme: ThemeData(colorSchemeSeed: _seed),
    darkTheme: ThemeData(colorSchemeSeed: _seed, brightness: Brightness.dark),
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
  late final generateHighlight = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final source = SourceController();
  final editorFrame = GlobalKey();
  final editorScroll = ScrollController();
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
      if (await preferences.getBool(key) == true) return;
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

  Future<void> pasteDocument() async {
    //
    //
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
    if (source.text.isNotEmpty &&
        source.text != sample &&
        !await confirm(
          'Replace current code?',
          'Pasting replaces the entire document.',
          'Replace',
        )) {
      return;
    }
    if (!mounted) return;
    final document = text;
    setState(() {
      source.value = TextEditingValue(
        text: document,
        selection: const TextSelection.collapsed(offset: 0),
      );
      preview = false;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      generateHighlight.forward(from: 0);
    }
  }

  void showPdf() {
    focus.unfocus();
    setState(() => preview = true);
  }

  void jumpToLine(int offset) {
    source.selection = TextSelection.collapsed(offset: offset);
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

  Future<void> saveResume(String name, Uint8List bytes) async {
    const channel = MethodChannel('mycvcode/downloads');
    try {
      final saved = await channel.invokeMethod<String>('save', {
        'filename': name,
        'pdf': bytes,
      });
      if (mounted) message('Saved to Downloads/MyCvCode/${saved ?? name}');
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.code == 'permission'
                ? 'Allow storage access to save in Downloads/MyCvCode.'
                : 'Could not save in Downloads/MyCvCode. Your PDF is ready to share.',
          ),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => saveResume(name, bytes),
          ),
        ),
      );
    } on MissingPluginException {
      if (mounted) {
        message('Android saving unavailable. Your PDF is ready to share.');
      }
    }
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
        await saveResume(doc.pdfName, bytes);
        if (!mounted) return;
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
        Container(
          color: colors.surfaceContainerHigh,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              Icon(Icons.code, color: colors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'resume.tex',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: colors.surfaceContainer,
          child: InkWell(
            onTap: () => jumpToLine(0),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.push_pin_outlined,
                    color: colors.primary,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text('1', style: TextStyle(color: colors.primary)),
                  const SizedBox(width: 10),
                  Text(
                    'pdf name:',
                    style: TextStyle(color: colors.onSurface, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      declaredPdfName(source.text) ?? 'Not found',
                      style: TextStyle(
                        color: colors.primary,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.vertical_align_top,
                    color: colors.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (gmailStart(source.text) case final gmail?)
          Material(
            color: colors.surfaceContainer,
            child: InkWell(
              onTap: () => jumpToLine(gmail.offset),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(Icons.mail_outline, color: colors.primary, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      '${gmail.line}',
                      style: TextStyle(color: colors.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Gmail start',
                        style: TextStyle(color: colors.onSurface, fontSize: 13),
                      ),
                    ),
                    Text(
                      gmail.enabled ? 'ON' : 'OFF',
                      style: TextStyle(
                        color: gmail.enabled
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.vertical_align_bottom,
                      color: colors.primary,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: CustomPaint(
            key: editorFrame,
            foregroundPainter: LineNumbers(
              editorFrame,
              source,
              editorScroll,
              colors.onSurfaceVariant,
            ),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
          child: Row(
            children: [
              Text('pdfLaTeX', style: TextStyle(color: colors.primary)),
              const Spacer(),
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

  Widget output() => ColoredBox(
    color: colors.surfaceContainerHighest,
    child: Column(
      children: [
        Container(
          height: 52,
          color: colors.surface,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dirty ? 'Previous PDF' : pdfName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                busy
                    ? 'Compiling…'
                    : dirty
                    ? 'Out of date'
                    : 'Up to date',
                style: TextStyle(color: dirty ? colors.error : colors.primary),
              ),
            ],
          ),
        ),
        Expanded(
          child: PdfPreview(
            key: ObjectKey(pdf),
            pdfFileName: pdfName,
            build: (_) => pdf!,
            useActions: false,
            canDebug: false,
            scrollViewDecoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
            ),
            padding: const EdgeInsets.all(18),
            onError: (_, _) => const Center(
              child: Text('Preview unavailable. Save the PDF to open it.'),
            ),
          ),
        ),
      ],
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
            : Column(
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
                                        onThemeChanged: widget.onThemeChanged,
                                      ),
                                    ),
                                  );
                              if (mounted && replay == true) await runGuide();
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
                                  (!dirty || guideStep == GuideStep.download)))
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
                                      (generateHighlight.value * 2 % 1) * 3 -
                                      1.5;
                                  return ShaderMask(
                                    blendMode: BlendMode.srcATop,
                                    shaderCallback: (bounds) => LinearGradient(
                                      begin: Alignment(center - 0.45, -0.2),
                                      end: Alignment(center + 0.45, 0.2),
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
                  if (!compact && dirty)
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        'Generate sends your LaTeX resume to latex.ytotech.com. The filename and Gmail metadata are removed first.',
                        style: TextStyle(fontSize: 12, color: colors.onSurface),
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
      ),
    );
  }
}
