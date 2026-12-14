import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/config/detection_config.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/fall_detector.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/motion_analyzer.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/stable_value_debouncer.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/entities/movement_activity.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/entities/motion_sample.dart';

void main() {
  group('FallDetector', () {
    final start = DateTime.utc(2026);

    test('requires an impact above normal gravity after free fall', () {
      final detector = FallDetector();

      expect(detector.analyze(23, start), isFalse);
      expect(detector.analyze(2.5, start), isFalse);
      expect(
        detector.analyze(2.5, start.add(const Duration(milliseconds: 150))),
        isFalse,
      );
      expect(
        detector.analyze(9.8, start.add(const Duration(milliseconds: 160))),
        isFalse,
      );
      expect(
        detector.analyze(12.5, start.add(const Duration(milliseconds: 200))),
        isTrue,
      );
    });

    test('ignores a hand-like motion and detects moderate falls repeatedly',
        () {
      final detector = FallDetector();
      final start = DateTime.utc(2026);

      expect(detector.analyze(9.8, start), isFalse);
      expect(detector.analyze(3.2, start.add(const Duration(milliseconds: 10))),
          isFalse);
      expect(
          detector.analyze(3.2, start.add(const Duration(milliseconds: 130))),
          isFalse);
      expect(
          detector.analyze(9.8, start.add(const Duration(milliseconds: 150))),
          isFalse);
      expect(
          detector.analyze(12.2, start.add(const Duration(milliseconds: 600))),
          isFalse);

      expect(detector.analyze(3.2, start.add(const Duration(seconds: 6))),
          isFalse);
      expect(
          detector.analyze(3.2, start.add(const Duration(milliseconds: 6120))),
          isFalse);
      expect(
          detector.analyze(12.2, start.add(const Duration(milliseconds: 6140))),
          isTrue);
    });
  });

  group('MotionAnalyzer', () {
    test('detects soft, normal, and brisk walking without calling it running',
        () {
      expect(
        _activityAtIntervals(
          [1200, 1200],
          pulseAmplitude: 2.0,
          pulseDuration: const Duration(milliseconds: 120),
        ),
        MovementActivity.walking,
      );
      expect(
        _activityAtIntervals(
          [800, 800],
          pulseAmplitude: 2.0,
          pulseDuration: const Duration(milliseconds: 120),
        ),
        MovementActivity.walking,
      );
      expect(_activityAtIntervals([440, 440]), MovementActivity.walking);
      expect(_activityAtIntervals([360]), MovementActivity.running);
      expect(_activityAtIntervals([510]), MovementActivity.still);
      expect(_activityAtIntervals([510, 510]), MovementActivity.walking);
      expect(
        _activityAtIntervals([510, 510], pulseAmplitude: 8),
        MovementActivity.running,
      );
      expect(
        _activityAtIntervals(
          [300, 520],
          pulseDuration: const Duration(milliseconds: 120),
        ),
        MovementActivity.walking,
      );
    });

    test('does not classify isolated movements as activity', () {
      final analyzer = MotionAnalyzer();
      final start = DateTime.utc(2026);
      late MotionFrame frame;

      for (var index = 0; index <= 35; index++) {
        final time = start.add(Duration(milliseconds: index * 20));
        final isImpulse = index == 5 || index == 35;
        frame = analyzer.analyze(
          MotionSample(
            x: isImpulse ? 2 : 0,
            y: 0,
            z: 9.8,
            time: time,
          ),
        );
      }

      expect(frame.activity, MovementActivity.still);
      expect(frame.totalSteps, 0);
    });

    test('does not count short phone-motion bursts as steps', () {
      expect(_frameAtIntervals([350, 350]).totalSteps, 0);
      expect(_frameAtIntervals([350, 900, 350]).totalSteps, 0);
    });

    test('counts a sustained, regular sequence and then each following step',
        () {
      expect(_frameAtIntervals([400, 400, 400]).totalSteps, 4);
      expect(_frameAtIntervals([400, 400, 400, 400]).totalSteps, 5);
    });
  });

  group('StableValueDebouncer', () {
    test('emits a changed value only after it stays stable', () {
      final debouncer = StableValueDebouncer<MovementActivity>(
        hold: DetectionConfig.defaults.debounceHold,
      );
      final start = DateTime.utc(2026);

      expect(debouncer.offer(MovementActivity.walking, start), isNull);
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(milliseconds: 1299)),
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(milliseconds: 1300)),
        ),
        MovementActivity.walking,
      );
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(seconds: 2)),
        ),
        isNull,
      );
    });

    test('confirms activity and still states after the stability hold', () {
      final debouncer = StableValueDebouncer<MovementActivity>(
        hold: DetectionConfig.defaults.debounceHold,
      );
      final start = DateTime.utc(2026);

      expect(debouncer.offer(MovementActivity.walking, start), isNull);
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(milliseconds: 1300)),
        ),
        MovementActivity.walking,
      );
      expect(
        debouncer.offer(
          MovementActivity.running,
          start.add(const Duration(milliseconds: 1400)),
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.running,
          start.add(const Duration(milliseconds: 2700)),
        ),
        MovementActivity.running,
      );
      expect(
        debouncer.offer(
          MovementActivity.still,
          start.add(const Duration(milliseconds: 2710)),
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.still,
          start.add(const Duration(milliseconds: 4010)),
        ),
        MovementActivity.still,
      );
    });

    test('confirms running immediately but keeps other transitions debounced',
        () {
      final debouncer = StableValueDebouncer<MovementActivity>(
        hold: DetectionConfig.defaults.debounceHold,
      );
      final start = DateTime.utc(2026);

      expect(
        debouncer.offer(
          MovementActivity.running,
          start,
          immediate: true,
        ),
        MovementActivity.running,
      );
      expect(
        debouncer.offer(
          MovementActivity.running,
          start.add(const Duration(milliseconds: 100)),
          immediate: true,
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(milliseconds: 200)),
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(milliseconds: 1500)),
        ),
        MovementActivity.walking,
      );
    });
  });
}

MovementActivity _activityAtIntervals(
  List<int> intervals, {
  double pulseAmplitude = 2,
  Duration pulseDuration = const Duration(milliseconds: 20),
}) =>
    _frameAtIntervals(
      intervals,
      pulseAmplitude: pulseAmplitude,
      pulseDuration: pulseDuration,
    ).activity;

MotionFrame _frameAtIntervals(
  List<int> intervals, {
  double pulseAmplitude = 2,
  Duration pulseDuration = const Duration(milliseconds: 20),
}) {
  final analyzer = MotionAnalyzer();
  final start = DateTime.utc(2026);
  final stepTimes = <int>[100];
  for (final interval in intervals) {
    stepTimes.add(stepTimes.last + interval);
  }
  final sampleCount = ((stepTimes.last + 100) / 20).ceil();
  late MotionFrame frame;

  for (var index = 0; index <= sampleCount; index++) {
    final time = start.add(Duration(milliseconds: index * 20));
    final sampleMs = index * 20;
    final isImpulse = stepTimes.any(
      (stepTime) =>
          sampleMs >= stepTime &&
          sampleMs < stepTime + pulseDuration.inMilliseconds,
    );
    frame = analyzer.analyze(
      MotionSample(
        x: isImpulse ? pulseAmplitude : 0,
        y: 0,
        z: 9.8,
        time: time,
      ),
    );
  }
  return frame;
}
