import 'package:davutpasa_run/core/input/game_input.dart';
import 'package:davutpasa_run/core/input/touch_gesture_tracker.dart';
import 'package:davutpasa_run/shared/constants.dart';
import 'package:flutter_test/flutter_test.dart';

/// Touch controls: swipes measured from where the finger lands, unclear
/// diagonals wait for a clear direction, and double tap (BinBin) is detected
/// without holding up taps on HUD buttons.
void main() {
  group('classifySwipe', () {
    test('clear swipes map to the four actions', () {
      expect(classifySwipe(const Offset(40, 5)), SwipeAction.right);
      expect(classifySwipe(const Offset(-40, 5)), SwipeAction.left);
      expect(classifySwipe(const Offset(5, -40)), SwipeAction.jump);
      expect(classifySwipe(const Offset(5, 40)), SwipeAction.slide);
    });

    test('too short or unclear swipes are not decided while moving', () {
      expect(classifySwipe(const Offset(10, 0)), isNull);
      expect(classifySwipe(const Offset(24, -24)), isNull);
    });

    test('an unclear swipe on release takes the dominant axis', () {
      expect(
        classifySwipe(const Offset(30, -32), released: true),
        SwipeAction.jump,
      );
      expect(
        classifySwipe(const Offset(-33, 30), released: true),
        SwipeAction.left,
      );
      expect(classifySwipe(const Offset(10, 0), released: true), isNull);
    });
  });

  group('TouchGestureTracker', () {
    late List<SwipeAction> swipes;
    late int doubleTaps;
    late TouchGestureTracker tracker;

    setUp(() {
      swipes = [];
      doubleTaps = 0;
      tracker = TouchGestureTracker(
        onSwipe: (delta, {required released}) {
          final action = classifySwipe(delta, released: released);
          if (action != null) {
            swipes.add(action);
          }
          return action != null;
        },
        onDoubleTap: () => doubleTaps++,
      );
    });

    Duration ms(int value) => Duration(milliseconds: value);

    void tap(int pointer, Offset at, int downMs, int upMs) {
      tracker
        ..pointerDown(pointer, at, ms(downMs))
        ..pointerUp(pointer, at, ms(upMs));
    }

    test('a swipe fires after minSwipeDistance of finger travel', () {
      const start = Offset(100, 400);
      tracker.pointerDown(1, start, ms(0));
      var travelled = 0.0;
      while (swipes.isEmpty && travelled < 200) {
        travelled += 2;
        tracker.pointerMove(1, start + Offset(travelled, 0));
      }
      expect(swipes, [SwipeAction.right]);
      expect(
        travelled,
        lessThanOrEqualTo(GameConstants.minSwipeDistance + 2),
      );
    });

    test('a short flick that ends between move events still counts', () {
      tracker
        ..pointerDown(1, const Offset(100, 400), ms(0))
        ..pointerMove(1, const Offset(100, 390))
        ..pointerUp(1, const Offset(100, 365), ms(60));
      expect(swipes, [SwipeAction.jump]);
    });

    test('a diagonal start that turns into a clear swipe is not lost', () {
      const start = Offset(100, 400);
      tracker.pointerDown(1, start, ms(0));
      var p = start;
      for (var i = 0; i < 4; i++) {
        p += const Offset(8, -8);
        tracker.pointerMove(1, p);
      }
      expect(swipes, isEmpty);
      for (var i = 0; i < 4; i++) {
        p += const Offset(0, -15);
        tracker.pointerMove(1, p);
      }
      expect(swipes, [SwipeAction.jump]);
    });

    test('one action per touch', () {
      tracker
        ..pointerDown(1, const Offset(100, 400), ms(0))
        ..pointerMove(1, const Offset(140, 400))
        ..pointerMove(1, const Offset(140, 300))
        ..pointerUp(1, const Offset(140, 300), ms(100));
      expect(swipes, [SwipeAction.right]);
    });

    test('two quick taps are a double tap', () {
      tap(1, const Offset(200, 300), 0, 60);
      tap(2, const Offset(204, 302), 180, 240);
      expect(doubleTaps, 1);
      expect(swipes, isEmpty);
    });

    test('slow, distant or swiping taps are not a double tap', () {
      tap(1, const Offset(200, 300), 0, 60);
      tap(2, const Offset(200, 300), 600, 660); // too slow
      expect(doubleTaps, 0);

      tap(3, const Offset(200, 300), 1000, 1050);
      tap(4, const Offset(380, 300), 1150, 1200); // too far apart
      expect(doubleTaps, 0);

      tap(5, const Offset(200, 300), 2000, 2050);
      tracker
        ..pointerDown(6, const Offset(200, 300), ms(2150))
        ..pointerMove(6, const Offset(200, 250))
        ..pointerUp(6, const Offset(200, 250), ms(2200)); // swipe, not a tap
      expect(doubleTaps, 0);
      expect(swipes, [SwipeAction.jump]);
    });

    test('a third quick tap does not trigger a second double tap', () {
      tap(1, const Offset(200, 300), 0, 50);
      tap(2, const Offset(200, 300), 120, 170);
      tap(3, const Offset(200, 300), 240, 290);
      expect(doubleTaps, 1);
    });

    test('a second finger is ignored while the first is down', () {
      tracker
        ..pointerDown(1, const Offset(100, 400), ms(0))
        ..pointerDown(2, const Offset(300, 400), ms(10))
        ..pointerMove(2, const Offset(300, 300))
        ..pointerUp(2, const Offset(300, 300), ms(50))
        ..pointerMove(1, const Offset(60, 400))
        ..pointerUp(1, const Offset(60, 400), ms(80));
      expect(swipes, [SwipeAction.left]);
    });

    test('a cancelled touch does nothing', () {
      tracker
        ..pointerDown(1, const Offset(100, 400), ms(0))
        ..pointerMove(1, const Offset(110, 400))
        ..pointerCancel(1)
        ..pointerDown(2, const Offset(100, 400), ms(100))
        ..pointerUp(2, const Offset(100, 400), ms(150));
      expect(swipes, isEmpty);
      expect(doubleTaps, 0);
    });
  });
}
