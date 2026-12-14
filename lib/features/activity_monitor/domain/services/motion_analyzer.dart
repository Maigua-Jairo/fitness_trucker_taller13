import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../config/detection_config.dart';
import '../entities/motion_sample.dart';
import '../entities/movement_activity.dart';

/// Convierte muestras crudas en actividad y expone las métricas intermedias
/// (RMS, intervalo entre pasos y total de pasos) para poder calibrar.
class MotionAnalyzer {
  MotionAnalyzer({this.config = DetectionConfig.defaults});

  final DetectionConfig config;

  double? _gx;
  double? _gy;
  double? _gz;

  final Queue<(DateTime, double)> _linearHistory = Queue();
  final Queue<DateTime> _stepTimes = Queue();
  final Queue<DateTime> _stepCountCandidates = Queue();
  bool _aboveThreshold = false;
  bool _stepCountSequenceConfirmed = false;
  int _totalSteps = 0;

  // Diagnóstico: pico de la aceleración lineal durante el cruce actual
  double _currentPeak = 0;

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
      totalSteps: _totalSteps,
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
      _currentPeak = linear;

      var lastStep = _stepTimes.isEmpty ? null : _stepTimes.last;
      if (lastStep != null && t.difference(lastStep) > config.stepTimeout) {
        _stepTimes.clear();
        lastStep = null;
      }

      if (lastStep == null || t.difference(lastStep) >= config.stepRefractory) {
        _stepTimes.add(t);
        _recordStepCountCandidate(t);
        if (_stepTimes.length > config.minimumStepsForClassification) {
          _stepTimes.removeFirst();
        }
        if (kDebugMode) {
          final gap = lastStep == null
              ? '-'
              : '${t.difference(lastStep).inMilliseconds} ms';
          debugPrint('[PASOS] candidato lineal=${linear.toStringAsFixed(2)} intervalo=$gap total=$_totalSteps');
        }
      } else {
        if (kDebugMode) {
          debugPrint('[PASOS] DESCARTADO por refractario  lineal=${linear.toStringAsFixed(2)}  desde último=${t.difference(lastStep).inMilliseconds} ms');
        }
      }
    } else if (_aboveThreshold) {
      if (linear > _currentPeak) _currentPeak = linear;
      if (linear < threshold * config.stepHysteresisRatio) {
        _aboveThreshold = false;
        if (kDebugMode) {
          debugPrint('[PASOS] fin del cruce, pico=${_currentPeak.toStringAsFixed(2)}');
        }
      }
    }
  }

  void _recordStepCountCandidate(DateTime time) {
    // Modo inmediato: cuenta cada paso válido sin esperar secuencia previa
    if (config.stepSequenceConfirmationCount <= 1) {
      _totalSteps++;
      return;
    }

    final previous = _stepCountCandidates.isEmpty
        ? null
        : _stepCountCandidates.last;
    if (previous != null && time.difference(previous) > config.stepTimeout) {
      _stepCountCandidates.clear();
      _stepCountSequenceConfirmed = false;
    }

    _stepCountCandidates.add(time);
    while (_stepCountCandidates.length >
        config.stepSequenceConfirmationCount) {
      _stepCountCandidates.removeFirst();
    }

    if (!_hasConsistentStepSequence()) {
      if (_stepCountSequenceConfirmed) {
        _stepCountCandidates
          ..clear()
          ..add(time);
        _stepCountSequenceConfirmed = false;
      }
      return;
    }

    if (_stepCountSequenceConfirmed) {
      _totalSteps++;
    } else {
      _totalSteps += config.stepSequenceConfirmationCount;
      _stepCountSequenceConfirmed = true;
    }
  }

  bool _hasConsistentStepSequence() {
    if (_stepCountCandidates.length < config.stepSequenceConfirmationCount) {
      return false;
    }
    if (_stepCountCandidates.length < 2) {
      return true;
    }

    final times = _stepCountCandidates.toList();
    final intervals = <double>[];
    for (var i = 1; i < times.length; i++) {
      final interval =
          times[i].difference(times[i - 1]).inMicroseconds / 1e6;
      if (interval > config.stepTimeout.inMilliseconds / 1000) return false;
      intervals.add(interval);
    }

    final average =
        intervals.reduce((total, interval) => total + interval) /
        intervals.length;
    return intervals.every(
      (interval) =>
          (interval - average).abs() <= config.stepIntervalToleranceSeconds,
    );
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
    if (_stepTimes.isEmpty) return MovementActivity.still;
    if (now.difference(_stepTimes.last) > config.stepTimeout) {
      return MovementActivity.still;
    }
    // Si la energía (RMS) ya supera el umbral de carrera, clasifica de inmediato
    if (rms >= config.runningMinRms) return MovementActivity.running;
    if (_stepTimes.length < config.minimumStepsForRunning ||
        averageInterval == null) {
      return MovementActivity.still;
    }
    if (_hasRunningCadence(rms)) return MovementActivity.running;
    return _stepTimes.length >= config.minimumStepsForClassification
        ? MovementActivity.walking
        : MovementActivity.still;
  }

  bool _hasRunningCadence(double rms) {
    if (rms >= config.runningMinRms) return true;
    final times = _stepTimes.toList();
    if (times.length < 2) return false;

    final lastInterval =
        times.last.difference(times[times.length - 2]).inMicroseconds / 1e6;
    if (lastInterval <= config.fastRunningIntervalSeconds) return true;

    final intervals = <double>[];
    for (var i = 1; i < times.length; i++) {
      final interval =
          times[i].difference(times[i - 1]).inMicroseconds / 1e6;
      if (interval > config.runningMaxIntervalSeconds) return false;
      intervals.add(interval);
    }

    return intervals.every(
      (interval) => interval <= config.fastRunningIntervalSeconds,
    );
  }
}