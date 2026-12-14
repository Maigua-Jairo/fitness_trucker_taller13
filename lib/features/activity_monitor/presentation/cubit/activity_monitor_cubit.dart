import 'dart:async';
import 'dart:collection';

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
    this.diagnostics,
    this.permissionDenied = false,
    this.fallEventId = 0,
  });

  final bool monitoring;
  final MovementActivity? activity;
  final MotionDiagnostics? diagnostics;
  final bool permissionDenied;

  /// Se incrementa en cada caída detectada para disparar la alerta una vez.
  final int fallEventId;

  ActivityMonitorState copyWith({
    bool? monitoring,
    MovementActivity? activity,
    bool clearActivity = false,
    MotionDiagnostics? diagnostics,
    bool? permissionDenied,
    int? fallEventId,
  }) {
    return ActivityMonitorState(
      monitoring: monitoring ?? this.monitoring,
      activity: clearActivity ? null : (activity ?? this.activity),
      diagnostics: diagnostics ?? this.diagnostics,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      fallEventId: fallEventId ?? this.fallEventId,
    );
  }

  @override
  List<Object?> get props => [
        monitoring,
        activity,
        diagnostics,
        permissionDenied,
        fallEventId,
      ];
}

class ActivityMonitorCubit extends Cubit<ActivityMonitorState> {
  ActivityMonitorCubit({
    required AccelerometerSource source,
    required VoiceAnnouncer voice,
  })  : _source = source,
        _voice = voice,
        super(const ActivityMonitorState());

  final AccelerometerSource _source;
  final VoiceAnnouncer _voice;

  /// Configuración calibrada:
  /// - Conteo de pasos inmediato (1 paso)
  /// - Impulso de carrera detectado con runningMinRms: 0.55 y confirmado a los 1.3 s
  /// - Reposo estable (stillRms: 0.28, rmsWindow: 1.2 s) para evitar rebotes al parar
  static final DetectionConfig _liveVoiceConfig =
      DetectionConfig.defaults.copyWith(
    stepSequenceConfirmationCount: 1,
    stepThreshold: 0.85,
    stillRms: 0.28,
    rmsWindow: const Duration(milliseconds: 1200),
    stepTimeout: const Duration(milliseconds: 1400),
    runningMinRms: 0.55,
    fastRunningIntervalSeconds: 0.45,
    runningMaxIntervalSeconds: 0.62,
    debounceHold: const Duration(milliseconds: 1300),
  );

  MotionAnalyzer? _analyzer;
  FallDetector? _fallDetector;
  StableValueDebouncer<MovementActivity>? _debouncer;
  StreamSubscription<MotionSample>? _subscription;

  final Queue<DateTime> _recentTimestamps = Queue<DateTime>();
  final Queue<(DateTime, double)> _recentRawMagnitudes =
      Queue<(DateTime, double)>();
  DateTime? _lastDiagnosticsEmit;

  Future<void> start() async {
    if (state.monitoring) return;

    final granted = await _source.requestPermission();
    if (!granted) {
      emit(state.copyWith(permissionDenied: true));
      return;
    }

    await _voice.init();

    _analyzer = MotionAnalyzer(config: _liveVoiceConfig);
    _fallDetector = FallDetector();
    _debouncer = StableValueDebouncer<MovementActivity>(
      hold: _liveVoiceConfig.debounceHold,
    );
    _recentTimestamps.clear();
    _recentRawMagnitudes.clear();
    _lastDiagnosticsEmit = null;

    _subscription = _source.samples.listen(_onSample);
    emit(
      state.copyWith(
        monitoring: true,
        clearActivity: true,
        permissionDenied: false,
      ),
    );
  }

  Future<void> stop() async {
    if (!state.monitoring) return;
    await _subscription?.cancel();
    _subscription = null;
    await _voice.dispose();
    emit(state.copyWith(monitoring: false));
  }

  void _onSample(MotionSample sample) {
    final analyzer = _analyzer;
    final fallDetector = _fallDetector;
    final debouncer = _debouncer;
    if (analyzer == null || fallDetector == null || debouncer == null) return;

    final frame = analyzer.analyze(sample);
    final fallDetected = fallDetector.analyze(frame.rawMagnitude, sample.time);

    if (fallDetected) {
      final diagnostics = _buildDiagnostics(
        frame,
        sample.time,
        state.activity ?? frame.activity,
      );
      unawaited(_voice.speak('Detecté una posible caída. ¿Estás bien?'));
      emit(
        state.copyWith(
          diagnostics: diagnostics,
          fallEventId: state.fallEventId + 1,
        ),
      );
      return;
    }

    final confirmed = debouncer.offer(frame.activity, sample.time);
    if (confirmed != null) {
      final diagnostics = _buildDiagnostics(frame, sample.time, confirmed);
      unawaited(_voice.speak(_announcementFor(confirmed)));
      emit(state.copyWith(activity: confirmed, diagnostics: diagnostics));
      return;
    }

    // Refresca el panel visual cada ~150 ms sin saturar el hilo de UI
    final lastEmit = _lastDiagnosticsEmit;
    if (lastEmit == null ||
        sample.time.difference(lastEmit) >= const Duration(milliseconds: 150)) {
      _lastDiagnosticsEmit = sample.time;
      final diagnostics = _buildDiagnostics(
        frame,
        sample.time,
        state.activity ?? frame.activity,
      );
      emit(state.copyWith(diagnostics: diagnostics));
    }
  }

  MotionDiagnostics _buildDiagnostics(
    MotionFrame frame,
    DateTime now,
    MovementActivity displayActivity,
  ) {
    _recentTimestamps.add(now);
    while (_recentTimestamps.isNotEmpty &&
        now.difference(_recentTimestamps.first) > const Duration(seconds: 1)) {
      _recentTimestamps.removeFirst();
    }

    _recentRawMagnitudes.add((now, frame.rawMagnitude));
    while (_recentRawMagnitudes.isNotEmpty &&
        now.difference(_recentRawMagnitudes.first.$1) >
            const Duration(seconds: 3)) {
      _recentRawMagnitudes.removeFirst();
    }

    var peakRaw = frame.rawMagnitude;
    for (final (_, mag) in _recentRawMagnitudes) {
      if (mag > peakRaw) peakRaw = mag;
    }

    return MotionDiagnostics(
      sampleRate: _recentTimestamps.length,
      totalSteps: frame.totalSteps,
      rawMagnitude: frame.rawMagnitude,
      peakRaw: peakRaw,
      rms: frame.rms,
      averageInterval: frame.averageInterval,
      activity: displayActivity,
    );
  }

  String _announcementFor(MovementActivity activity) {
    switch (activity) {
      case MovementActivity.still:
        return 'Estás quieto';
      case MovementActivity.walking:
        return 'Cambiaste a caminata';
      case MovementActivity.running:
        return 'Estás corriendo';
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _voice.dispose();
    return super.close();
  }
}