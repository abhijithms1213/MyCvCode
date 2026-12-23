import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

Future<Uint8List> compileLatex(String source) async {
  final response = await http
      .post(
        Uri.https('latex.ytotech.com', '/builds/sync'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'compiler': 'pdflatex',
          'resources': [
            {'main': true, 'content': source},
          ],
        }),
      )
      .timeout(const Duration(seconds: 60));
  final bytes = response.bodyBytes;
  if (response.statusCode ~/ 100 == 2 &&
      String.fromCharCodes(bytes.take(5)) == '%PDF-') {
    return bytes;
  }
  if (response.statusCode == 429) {
    throw const FormatException('Compiler busy. Wait a minute and try again.');
  }
  String? log;
  try {
    final data = jsonDecode(utf8.decode(bytes, allowMalformed: true));
    if (data is Map && data['log_files'] is Map) {
      log = (data['log_files'] as Map).values.join('\n');
    }
  } on FormatException {
    // A service failure may return HTML.
  }
  if (log != null && log.isNotEmpty) {
    final lines = log.split('\n');
    final index = lines.indexWhere((l) => RegExp(r'\.tex:\d+:|^!').hasMatch(l));
    throw FormatException(
      lines
          .skip(index < 0 ? (lines.length - 18).clamp(0, lines.length) : index)
          .take(18)
          .join('\n'),
    );
  }
  throw FormatException(
    'Compiler returned HTTP ${response.statusCode}. Check your source or try again later.',
  );
}
