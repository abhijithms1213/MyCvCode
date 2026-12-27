class ResumeDocument {
  const ResumeDocument({
    required this.latex,
    required this.pdfName,
    required this.gmailEnabled,
    this.fillEnabled = false,
    this.recipient = '',
    this.subject = '',
    this.body = '',
    this.hasEnd = false,
  });

  final String latex;
  final String pdfName;
  final bool gmailEnabled;
  final bool fillEnabled;
  final String recipient;
  final String subject;
  final String body;
  final bool hasEnd;

  String? get draftError {
    if (!gmailEnabled) return null;
    if (!hasEnd) return 'Close the Gmail block with % END.';
    if (!RegExp(
      r'^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$',
    ).hasMatch(recipient)) {
      return 'Enter a valid recipient email address.';
    }
    if (subject.isEmpty) return 'Add an email subject.';
    if (body.trim().isEmpty) return 'Add an email body.';
    return null;
  }
}

final _header = RegExp(r'^%\s*PDFNAME\b', caseSensitive: false);
final _gmail = RegExp(r'^%\s*GMAIL\b', caseSensitive: false);
final _gmailLine = RegExp(
  r'^[ \t]*%[ \t]*GMAIL[ \t]*:[ \t]*(ON|OFF)[ \t]*\r?$',
  caseSensitive: false,
  multiLine: true,
);

({int offset, int line, bool enabled})? gmailStart(String source) {
  final match = _gmailLine.firstMatch(source);
  if (match == null) return null;
  return (
    offset: match.start,
    line: '\n'.allMatches(source.substring(0, match.start)).length + 1,
    enabled: match[1]!.toUpperCase() == 'ON',
  );
}

final _end = RegExp(r'^%\s*END\s*$', caseSensitive: false);
final _field = RegExp(
  r'^(gmail_id|subject|body)\s*:\s*(.*)$',
  caseSensitive: false,
);

String? declaredPdfName(String source) {
  final end = source.indexOf(RegExp(r'[\r\n]'));
  final line = (end < 0 ? source : source.substring(0, end)).trim();
  final match = RegExp(
    r'^%\s*PDFNAME\s*:\s*([^\\/:*?"<>|\x00-\x1F]+)\.pdf\s*$',
    caseSensitive: false,
  ).firstMatch(line);
  final stem = match?.group(1)?.trim();
  if (stem == null || stem.isEmpty || stem == '.' || stem == '..') {
    return null;
  }
  return '$stem.pdf';
}

String _unquote(String raw) {
  final value = raw.trim().replaceFirst(RegExp(r',\s*$'), '').trimRight();
  if (value.startsWith("'") || value.startsWith('"')) {
    if (value.length < 2 || !value.endsWith(value[0])) return '';
    return value.substring(1, value.length - 1).trim();
  }
  return value;
}

/// Reads a first-line filename and a comment-only Gmail block.
/// Ordinary LaTeX comments outside the block remain in the document.
ResumeDocument parseResume(String source) {
  final lines = source
      .replaceFirst(RegExp('^\uFEFF'), '')
      .split(RegExp(r'\r\n?|\n'));
  final first = lines.first.trim();
  final code = <String>[];
  final bodyLines = <String>[];
  var inBlock = false, enabled = false, ended = false;
  var fillEnabled = false;
  var afterDocument = false;
  var recipient = '', subject = '', body = '', delimiter = '';

  for (var i = _header.hasMatch(first) ? 1 : 0; i < lines.length; i++) {
    final line = lines[i];
    final trimmed = line.trimLeft();
    // A missing GMAIL header must not leak email fields after the resume.
    final orphanField =
        afterDocument &&
        trimmed.startsWith('%') &&
        _field.hasMatch(trimmed.substring(1).trimLeft());
    if (!inBlock && !ended && (_gmail.hasMatch(trimmed) || orphanField)) {
      inBlock = true;
      enabled = RegExp(
        r'^%\s*GMAIL\s*:\s*ON\s*$',
        caseSensitive: false,
      ).hasMatch(trimmed);
      continue;
    }
    if (!inBlock) {
      if (trimmed.startsWith(r'\end{document}')) afterDocument = true;
      code.add(line);
      continue;
    }
    if (_end.hasMatch(trimmed)) {
      ended = true;
      inBlock = false;
      continue;
    }
    if (!trimmed.startsWith('%') && trimmed.isNotEmpty) {
      // An incomplete block must never swallow subsequent LaTeX commands.
      inBlock = false;
      code.add(line);
      continue;
    }
    if (!enabled) continue;
    final content = trimmed.replaceFirst(RegExp(r'^%[ \t]?'), '');
    if (delimiter.isNotEmpty) {
      if (content.trim().replaceFirst(RegExp(r',\s*$'), '') == delimiter) {
        body = bodyLines.join('\n');
        delimiter = '';
      } else {
        bodyLines.add(content);
      }
      continue;
    }
    final fill = RegExp(
      r'^FILL\s*:\s*(ON|OFF)\s*$',
      caseSensitive: false,
    ).firstMatch(content.trim());
    if (fill != null) {
      fillEnabled = fill[1]!.toUpperCase() == 'ON';
      continue;
    }
    final field = _field.firstMatch(content.trim());
    if (field == null) continue;
    final value = field[2]!;
    switch (field[1]!.toLowerCase()) {
      case 'gmail_id':
        recipient = _unquote(value);
      case 'subject':
        subject = _unquote(value);
      case 'body':
        if (value == "'''" || value == '"""') {
          delimiter = value;
          bodyLines.clear();
          body = '';
        } else {
          body = _unquote(value);
        }
    }
  }
  return ResumeDocument(
    latex: code.join('\n').trim(),
    pdfName: declaredPdfName(first) ?? 'resume.pdf',
    gmailEnabled: enabled,
    fillEnabled: fillEnabled,
    recipient: recipient,
    subject: subject,
    body: body,
    hasEnd: ended,
  );
}
