import 'package:flutter_test/flutter_test.dart';
import 'package:mycvcode/resume_document.dart';

const latex = r'''\documentclass{article}
% Ordinary comment
\begin{document}
Resume
\end{document}''';

const block = """% GMAIL: ON
% gmail_id: careers@reizend.ai
% subject: 'Application for Junior DevOps Engineer',
% body: '''
% Dear Hiring Manager,
%
% Please find my resume attached.
%
% Regards,
% Abhijith MS
% ''',
% END""";

void main() {
  test('extracts a draft and preserves paragraph breaks with CRLF input', () {
    final input = '% PDFNAME: Abhijith_MS.pdf\n\n$latex\n\n$block';
    final doc = parseResume(input.replaceAll('\n', '\r\n'));
    expect(doc.pdfName, 'Abhijith_MS.pdf');
    expect(doc.latex, latex);
    expect(doc.gmailEnabled, isTrue);
    expect(doc.recipient, 'careers@reizend.ai');
    expect(doc.subject, 'Application for Junior DevOps Engineer');
    expect(
      doc.body,
      'Dear Hiring Manager,\n\nPlease find my resume attached.\n\nRegards,\nAbhijith MS',
    );
    expect(doc.draftError, isNull);
  });

  test('OFF skips fields and END stops parsing', () {
    final doc = parseResume('$latex\n% GMAIL: OFF\n% END\n% Other');
    expect(doc.gmailEnabled, isFalse);
    expect(doc.body, isEmpty);
    expect(doc.latex, '$latex\n% Other');
    expect(doc.pdfName, 'resume.pdf');
  });

  test('malformed metadata keeps the PDF available without a usable draft', () {
    for (final bad in [
      block.replaceFirst('% END', ''),
      block.replaceFirst('careers@reizend.ai', 'invalid'),
      block.replaceFirst("% ''',", ''),
      block.replaceFirst('subject:', 'missing:'),
    ]) {
      final doc = parseResume('% PDFNAME: ../bad.pdf\n$latex\n$bad');
      expect(doc.latex, latex);
      expect(doc.pdfName, 'resume.pdf');
      expect(doc.draftError, isNotNull);
    }
  });

  test('missing Gmail header does not forward trailing email fields', () {
    final doc = parseResume('$latex\n${block.replaceFirst("% GMAIL: ON", "")}');
    expect(doc.gmailEnabled, isFalse);
    expect(doc.latex, latex);
  });
}
