import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mycvcode/compiler.dart';

void main() {
  test('sends the entire document and accepts PDF bytes', () async {
    const source = r'\documentclass{article}';
    final pdf = await http.runWithClient(
      () => compileLatex(source),
      () => MockClient((req) async {
        expect(jsonDecode(req.body)['resources'][0]['content'], source);
        return http.Response('%PDF-1.7', 201);
      }),
    );
    expect(ascii.decode(pdf), '%PDF-1.7');
  });

  test('extracts line errors from compiler logs', () async {
    await http.runWithClient(
      () => expectLater(
        compileLatex('bad'),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            startsWith('cv.tex:3:'),
          ),
        ),
      ),
      () => MockClient(
        (_) async => http.Response(
          jsonEncode({
            'log_files': {'cv.log': 'header\ncv.tex:3: Missing command'},
          }),
          400,
        ),
      ),
    );
  });
}
