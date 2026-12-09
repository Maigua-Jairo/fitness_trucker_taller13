import 'package:flutter_test/flutter_test.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/config/detection_config.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/fall_detector.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/stable_value_debouncer.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/entities/movement_activity.dart';

void main() {
  group('FallDetector', () {
    final start = DateTime.utc(2026);

    test('requires free fall followed by impact', () {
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
        detector.analyze(23, start.add(const Duration(milliseconds: 200))),
        isTrue,
      );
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
          start.add(const Duration(milliseconds: 999)),
        ),
        isNull,
      );
      expect(
        debouncer.offer(
          MovementActivity.walking,
          start.add(const Duration(seconds: 1)),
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
  });
}
