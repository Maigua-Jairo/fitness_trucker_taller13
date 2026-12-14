import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/sensors/accelerometer_source.dart';
import '../../data/voice/voice_announcer.dart';
import '../../domain/config/detection_config.dart';
import '../../domain/entities/motion_sample.dart';
import '../../domain/entities/movement_activity.dart';
import '../../domain/services/fall_detector.dart';
import '../../domain/services/motion_analyzer.dart';
import '../../domain/services/stable_value_debouncer.dart';

class ActivityMonitorState extends Equatable {
  const ActivityMonitorState({
    this.monitoring = false,
    this.activity,
    this.fallEventId = 0,
    this.permissionDenied = false,
    this.diagnostics,
  });

  final bool monitoring;
  final MovementActivity? activity;
  final int fallEventId;
  final bool permissionDenied;
  final MotionDiagnostics? diagnostics;

  ActivityMonitorState copyWith({
    bool? monitoring,
    MovementActivity? activity,
    int? fallEventId,
    bool? permissionDenied,
    MotionDiagnostics? diagnostics,
  }) {
    return ActivityMonitorState(
      monitoring: monitoring ?? this.monitoring,
      activity: activity ?? this.activity,
      fallEventId: fallEventId ?? this.fallEventId,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      diagnostics: diagnostics ?? this.diagnostics,
    );
  }

  @override
  List<Object?> get props =>
      [monitoring, activity, fallEventId, permissionDenied, diagnostics];
}

class ActivityMonitorCubit extends Cubit<ActivityMonitorState> {
  ActivityMonitorCubit({
    required AccelerometerSource source,
    required VoiceAnnouncer voice,
    DetectionConfig config = DetectionConfig.defaults,
  })  : _source = source,
        _voice = voice,
        _analyzer = MotionAnalyzer(config: config),
        _fallDetector = FallDetector(config: config),
        _debouncer = StableValueDebouncer<MovementActivity>(
          hold: config.debounceHold,
        ),
        super(const ActivityMonitorState());

  final AccelerometerSource _source;
  final VoiceAnnouncer _voice;
  final MotionAnalyzer _analyzer;
  final FallDetector _fallDetector;
  final StableValueDebouncer<MovementActivity> _debouncer;

  StreamSubscription<MotionSample>? _subscription;

  // Métricas para el diagnóstico
  int _samplesInSecond = 0;
  int _sampleRate = 0;
  DateTime? _secondStart;
  double _peakRaw = 0;
  DateTime? _peakWindowStart;
  DateTime? _lastDiagnosticAt;

  Future<void> start() async {
    if (state.monitoring) return;

    final granted = await _source.requestPermission();
    if (!granted) {
      emit(state.copyWith(permissionDenied: true));
      return;
    }

    await _voice.init();
    _subscription = _source.samples.listen(_onSample);
    emit(state.copyWith(monitoring: true, permissionDenied: false));
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    emit(state.copyWith(monitoring: false));
  }

  void _onSample(MotionSample sample) {
    final t = sample.time;
    final frame = _analyzer.analyze(sample);
    _updateRateAndPeak(frame, t);

    final fallDetected = _fallDetector.analyze(frame.rawMagnitude, t);
    if (fallDetected) {
      _voice.speak('Detecté una posible caída. ¿Estás bien?');
      emit(state.copyWith(fallEventId: state.fallEventId + 1));
    }

    final confirmed = _debouncer.offer(
      frame.activity,
      t,
      immediate: frame.activity == MovementActivity.running,
    );
    if (confirmed != null) {
      _voice.speak(confirmed.announcement);
      emit(state.copyWith(activity: confirmed));
    }

    if (_shouldEmitDiagnostics(t)) {
      emit(state.copyWith(
        diagnostics: MotionDiagnostics(
          sampleRate: _sampleRate,
          totalSteps: frame.totalSteps,
          rawMagnitude: frame.rawMagnitude,
          peakRaw: _peakRaw,
          rms: frame.rms,
          averageInterval: frame.averageInterval,
          activity: frame.activity,
        ),
      ));
    }
  }

  void _updateRateAndPeak(MotionFrame frame, DateTime t) {
    // Muestras por segundo
    _samplesInSecond++;
    _secondStart ??= t;
    if (t.difference(_secondStart!) >= const Duration(seconds: 1)) {
      _sampleRate = _samplesInSecond;
      _samplesInSecond = 0;
      _secondStart = t;
    }

    // Pico de magnitud bruta en ventanas de 3 s
    _peakWindowStart ??= t;
    if (t.difference(_peakWindowStart!) >= const Duration(seconds: 3)) {
      _peakRaw = 0;
      _peakWindowStart = t;
    }
    if (frame.rawMagnitude > _peakRaw) _peakRaw = frame.rawMagnitude;
  }

  /// Limita las actualizaciones de pantalla a 4 por segundo
  bool _shouldEmitDiagnostics(DateTime t) {
    final last = _lastDiagnosticAt;
    if (last != null &&
        t.difference(last) < const Duration(milliseconds: 250)) {
      return false;
    }
    _lastDiagnosticAt = t;
    return true;
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _voice.dispose();
    return super.close();
  }
}
