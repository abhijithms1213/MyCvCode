import 'package:flutter/widgets.dart';

/// Limits automatic selection scrolling while a finger or mouse is held down.
class EditorScrollController extends ScrollController {
  bool selecting = false;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastJump = 0;

  @override
  void jumpTo(double value) {
    if (selecting && hasClients) {
      final now = _clock.elapsedMilliseconds;
      final elapsed = (now - _lastJump).clamp(0, 50);
      _lastJump = now;
      final step = elapsed * 0.08;
      value = value.clamp(offset - step, offset + step);
    }
    super.jumpTo(value);
  }
}
