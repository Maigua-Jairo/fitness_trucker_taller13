import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../activity_monitor/data/sensors/accelerometer_source.dart';
import '../../../activity_monitor/domain/config/detection_config.dart';
import '../../../activity_monitor/domain/entities/motion_sample.dart';
import '../../../activity_monitor/domain/entities/movement_activity.dart';
import '../../../activity_monitor/domain/services/motion_analyzer.dart';
import '../../../activity_monitor/domain/services/stable_value_debouncer.dart';
import '../../../auth/domain/entities/step_data.dart';

class StepCounterState extends Equatable {
  const StepCounterState({
    this.tracking = false,
    this.data,
    this.permissionDenied = false,
  });

  final bool tracking;
  final StepData? data;
  final bool permissionDenied;

  StepCounterState copyWith({
    bool? tracking,
    StepData? data,
    bool? permissionDenied,
  }) {
    return StepCounterState(
      tracking: tracking ?? this.tracking,
      data: data ?? this.data,
      permissionDenied: permissionDenied ?? this.permissionDenied,
    );
  }

  @override
  List<Object?> get props => [tracking, data, permissionDenied];
}

/// Cuenta pasos con el mismo analizador que usa el reto.
/// Solo emite cuando cambian los pasos o la actividad confirmada,
/// para no reconstruir la UI con cada muestra del sensor (~50 por segundo).
class StepCounterCubit extends Cubit<StepCounterState> {
  StepCounterCubit({required AccelerometerSource source})
      : _source = source,
        super(const StepCounterState());

  final AccelerometerSource _source;

  MotionAnalyzer? _analyzer;
  StableValueDebouncer<MovementActivity>? _debouncer;
  StreamSubscription<MotionSample>? _subscription;
  MovementActivity _activity = MovementActivity.still;

  Future<void> start() async {
    if (state.tracking) return;

    final granted = await _source.requestPermission();
    if (!granted) {
      emit(state.copyWith(permissionDenied: true));
      return;
    }

    // Estado nuevo en cada inicio: sin pasos ni gravedad de la sesión anterior
    _analyzer = MotionAnalyzer();
    _debouncer = StableValueDebouncer<MovementActivity>(
      hold: DetectionConfig.defaults.debounceHold,
    );
    _activity = MovementActivity.still;

    _subscription = _source.samples.listen(_onSample);
    emit(state.copyWith(
      tracking: true,
      permissionDenied: false,
      data: _buildData(0),
    ));
  }

  Future<void> stop() async {
    await _subscription?.cancel();
    _subscription = null;
    emit(state.copyWith(tracking: false));
  }

  void _onSample(MotionSample sample) {
    final analyzer = _analyzer;
    final debouncer = _debouncer;
    if (analyzer == null || debouncer == null) return;

    final frame = analyzer.analyze(sample);

    final confirmed = debouncer.offer(frame.activity, sample.time);
    if (confirmed != null) _activity = confirmed;

    final current = state.data;
    final stepsChanged = current == null || current.stepCount != frame.totalSteps;
    final activityChanged = current == null ||
        current.activityType != _toActivityType(_activity);

    if (stepsChanged || activityChanged) {
      emit(state.copyWith(data: _buildData(frame.totalSteps)));
    }
  }

  StepData _buildData(int steps) {
    return StepData(
      stepCount: steps,
      activityType: _toActivityType(_activity),
      magnitude: 0,
    );
  }

  ActivityType _toActivityType(MovementActivity activity) {
    switch (activity) {
      case MovementActivity.walking:
        return ActivityType.walking;
      case MovementActivity.running:
        return ActivityType.running;
      case MovementActivity.still:
        return ActivityType.stationary;
    }
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}