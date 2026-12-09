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
  });

  final bool monitoring;

  /// Actividad confirmada (ya pasó el debounce y se anunció)
  final MovementActivity? activity;

  /// Se incrementa en cada caída para disparar el diálogo
  final int fallEventId;

  final bool permissionDenied;

  ActivityMonitorState copyWith({
    bool? monitoring,
    MovementActivity? activity,
    int? fallEventId,
    bool? permissionDenied,
  }) {
    return ActivityMonitorState(
      monitoring: monitoring ?? this.monitoring,
      activity: activity ?? this.activity,
      fallEventId: fallEventId ?? this.fallEventId,
      permissionDenied: permissionDenied ?? this.permissionDenied,
    );
  }

  @override
  List<Object?> get props =>
      [monitoring, activity, fallEventId, permissionDenied];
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

  Future<void> start() async {
    if (state.monitoring) return;

    final granted = await _source.requestActivityPermission();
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
    final frame = _analyzer.analyze(sample);

    // Caídas: sin debounce, el aviso es inmediato
    final fallDetected = _fallDetector.analyze(frame.rawMagnitude, sample.time);
    if (fallDetected) {
      _voice.speak('Detecté una posible caída. ¿Estás bien?');
      emit(state.copyWith(fallEventId: state.fallEventId + 1));
    }

    // Actividad: solo cuando el estado es estable y nuevo
    final confirmed = _debouncer.offer(frame.activity, sample.time);
    if (confirmed != null) {
      _voice.speak(confirmed.announcement);
      emit(state.copyWith(activity: confirmed));
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    await _voice.dispose();
    return super.close();
  }
}
