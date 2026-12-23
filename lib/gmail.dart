import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'resume_document.dart';

const _channel = MethodChannel('mycvcode/gmail');

bool get isIOS => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
bool get supportsGmail =>
    isIOS || (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

Future<void> openGmail(ResumeDocument document, Uint8List pdf) async {
  if (!document.gmailEnabled || document.draftError != null) return;
  await _channel.invokeMethod<void>('compose', {
    'to': document.recipient,
    'subject': document.subject,
    'body': document.body,
    'filename': document.pdfName,
    'pdf': pdf,
  });
}
