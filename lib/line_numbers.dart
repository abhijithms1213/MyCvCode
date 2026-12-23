import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Use the editor's laid-out caret positions so soft wraps, empty lines and
/// text scaling all match the source without laying out the document twice.
class LineNumbers extends CustomPainter {
  LineNumbers(this.frame, this.source, ScrollController scroll)
    : super(repaint: Listenable.merge([source, scroll]));

  final GlobalKey frame;
  final TextEditingController source;

  static RenderEditable? _editable(RenderObject root) {
    if (root is RenderEditable) return root;
    RenderEditable? result;
    root.visitChildren((child) {
      result ??= _editable(child);
    });
    return result;
  }

  static double? caretTop(GlobalKey frame, int offset) {
    final root = frame.currentContext?.findRenderObject();
    if (root == null) return null;
    final editor = _editable(root);
    if (editor == null || !editor.hasSize) return null;
    return editor.getLocalRectForCaret(TextPosition(offset: offset)).top;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final root = frame.currentContext?.findRenderObject();
    if (root is! RenderBox) return;
    final editor = _editable(root);
    if (editor == null || !editor.hasSize) return;
    final origin = editor.localToGlobal(Offset.zero, ancestor: root);
    final gutter = Rect.fromLTWH(0, origin.dy, origin.dx, editor.size.height);
    canvas.save();
    canvas.clipRect(gutter);
    final painter = TextPainter(textDirection: TextDirection.ltr);
    final text = source.text;
    var start = 0;
    var number = 1;
    while (start <= text.length) {
      final caret = editor.getLocalRectForCaret(TextPosition(offset: start));
      if (caret.top > editor.size.height) break;
      if (caret.bottom >= 0) {
        painter.text = TextSpan(
          text: '$number',
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 12,
            color: Color(0xff96a9c2),
          ),
        );
        painter.layout();
        painter.paint(
          canvas,
          Offset(
            origin.dx - painter.width - 10,
            origin.dy + caret.center.dy - painter.height / 2,
          ),
        );
      }
      final end = text.indexOf('\n', start);
      if (end == -1) break;
      start = end + 1;
      number++;
    }
    painter.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(LineNumbers oldDelegate) => true;
}
