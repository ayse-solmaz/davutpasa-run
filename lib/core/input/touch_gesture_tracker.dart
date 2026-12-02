import 'package:flutter/gestures.dart'
    show kDoubleTapSlop, kDoubleTapTimeout, kTouchSlop;
import 'package:flutter/widgets.dart';

import '../../shared/constants.dart';

/// Called with the finger's offset from where it landed. Returns true when
/// the swipe was used, so the rest of that touch is ignored.
typedef SwipeHandler = bool Function(Offset delta, {required bool released});

/// Turns raw pointer events into swipes and double taps for the game.
///
/// Fed from a `Listener` instead of `GestureDetector` recognizers on purpose:
/// it never enters the gesture arena, so a double-tap listener does not delay
/// taps on HUD and menu buttons by the double-tap timeout, and swipes are
/// measured from where the finger landed rather than from where the drag
/// recognizer accepted (which adds the touch slop to every swipe).
class TouchGestureTracker {
  TouchGestureTracker({required this.onSwipe, required this.onDoubleTap});

  final SwipeHandler onSwipe;
  final VoidCallback onDoubleTap;

  int? _pointer;
  Offset _downPosition = Offset.zero;
  Duration _downTime = Duration.zero;
  bool _swipeUsed = false;
  bool _movedPastTapSlop = false;

  Duration? _lastTapUpTime;
  Offset _lastTapPosition = Offset.zero;

  /// A finger touched down. Extra fingers are ignored while one is down.
  void pointerDown(int pointer, Offset position, Duration timeStamp) {
    if (_pointer != null) {
      return;
    }
    _pointer = pointer;
    _downPosition = position;
    _downTime = timeStamp;
    _swipeUsed = false;
    _movedPastTapSlop = false;
  }

  /// The tracked finger moved; fires a swipe once its direction is clear.
  void pointerMove(int pointer, Offset position) {
    if (pointer != _pointer || _swipeUsed) {
      return;
    }
    final delta = position - _downPosition;
    if (delta.distance > kTouchSlop) {
      _movedPastTapSlop = true;
    }
    if (delta.distance >= GameConstants.minSwipeDistance) {
      _swipeUsed = onSwipe(delta, released: false);
    }
  }

  /// The tracked finger lifted: finishes a pending swipe or counts a tap.
  void pointerUp(int pointer, Offset position, Duration timeStamp) {
    if (pointer != _pointer) {
      return;
    }
    _pointer = null;
    final delta = position - _downPosition;
    if (delta.distance > kTouchSlop) {
      _movedPastTapSlop = true;
    }

    if (!_swipeUsed && delta.distance >= GameConstants.minSwipeDistance) {
      _swipeUsed = onSwipe(delta, released: true);
    }
    if (_swipeUsed || _movedPastTapSlop) {
      _lastTapUpTime = null;
      return;
    }
    _registerTap(position, timeStamp);
  }

  /// The system took the touch away (e.g. a notification shade opened).
  void pointerCancel(int pointer) {
    if (pointer != _pointer) {
      return;
    }
    _pointer = null;
    _lastTapUpTime = null;
  }

  /// Like Flutter's double-tap recognizer: the second tap must land within
  /// [kDoubleTapTimeout] of the first one lifting, and near it.
  void _registerTap(Offset position, Duration upTime) {
    final lastUp = _lastTapUpTime;
    final isSecondTap = lastUp != null &&
        _downTime - lastUp <= kDoubleTapTimeout &&
        (position - _lastTapPosition).distance <= kDoubleTapSlop;
    if (isSecondTap) {
      _lastTapUpTime = null;
      onDoubleTap();
      return;
    }
    _lastTapUpTime = upTime;
    _lastTapPosition = position;
  }
}
