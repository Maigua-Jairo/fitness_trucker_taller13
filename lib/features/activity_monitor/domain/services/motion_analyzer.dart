import 'dart:collection';
import 'dart:math' as math;

import '../config/detection_config.dart';
import '../entities/motion_sample.dart';
import '../entities/movement_activity.dart';

/// Convierte muestras crudas en actividad y expone las métricas intermedias
/// (RMS e intervalo entre pasos) para poder calibrar.
class MotionAnalyzer {
  MotionAnalyzer({this.config = DetectionConfig.defaults});

  final DetectionConfig config;

  double? _gx;
  double? _gy;
  double? _gz;

  final Queue<(DateTime, double)> _linearHistory = Queue();
  final Queue<DateTime> _stepTimes = Queue();
  bool _aboveThreshold = false;

  MotionFrame analyze(MotionSample s) {
    final raw = math.sqrt(s.x * s.x + s.y * s.y + s.z * s.z);

    _updateGravity(s);
    final lx = s.x - _gx!;
    final ly = s.y - _gy!;
    final lz = s.z - _gz!;
    final linear = math.sqrt(lx * lx + ly * ly + lz * lz);

    _detectStep(linear, s.time);
    _linearHistory.add((s.time, linear));
    _trimHistory(s.time);

    final rms = _rms();
    final averageInterval = _averageInterval();

    return MotionFrame(
      time: s.time,
      rawMagnitude: raw,
      activity: _classify(s.time, rms, averageInterval),
      rms: rms,
      averageInterval: averageInterval,
    );
  }

  void _updateGravity(MotionSample s) {
    if (_gx == null) {
      _gx = s.x;
      _gy = s.y;
      _gz = s.z;
      return;
    }
    final a = config.gravityAlpha;
    _gx = a * _gx! + (1 - a) * s.x;
    _gy = a * _gy! + (1 - a) * s.y;
    _gz = a * _gz! + (1 - a) * s.z;
  }

  void _detectStep(double linear, DateTime t) {
    final threshold = config.stepThreshold;

    if (!_aboveThreshold && linear >= threshold) {
      _aboveThreshold = true;
      final lastStep = _stepTimes.isEmpty ? null : _stepTimes.last;
      if (lastStep == null || t.difference(lastStep) >= config.stepRefractory) {
        _stepTimes.add(t);
        if (_stepTimes.length > 4) _stepTimes.removeFirst();
      }
    } else if (_aboveThreshold &&
        linear < threshold * config.stepHysteresisRatio) {
      _aboveThreshold = false;
    }
  }

  void _trimHistory(DateTime now) {
    while (_linearHistory.isNotEmpty &&
        now.difference(_linearHistory.first.$1) > config.rmsWindow) {
      _linearHistory.removeFirst();
    }
  }

  double _rms() {
    if (_linearHistory.isEmpty) return 0;
    var sumSquares = 0.0;
    for (final (_, value) in _linearHistory) {
      sumSquares += value * value;
    }
    return math.sqrt(sumSquares / _linearHistory.length);
  }

  double? _averageInterval() {
    if (_stepTimes.length < 2) return null;
    final times = _stepTimes.toList();
    var totalSeconds = 0.0;
    for (var i = 1; i < times.length; i++) {
      totalSeconds += times[i].difference(times[i - 1]).inMicroseconds / 1e6;
    }
    return totalSeconds / (times.length - 1);
  }

  MovementActivity _classify(
    DateTime now,
    double rms,
    double? averageInterval,
  ) {
    if (rms < config.stillRms) return MovementActivity.still;
    if (averageInterval == null) return MovementActivity.still;
    if (now.difference(_stepTimes.last) > config.stepTimeout) {
      return MovementActivity.still;
    }
    return averageInterval <= config.runningMaxIntervalSeconds
        ? MovementActivity.running
        : MovementActivity.walking;
  }
}
