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

class StepSessionSummary extends Equatable {
  const StepSessionSummary({
    required this.steps,
    required this.calories,
    required this.durationSeconds,
    required this.predominantActivity,
  });

  final int steps;
  final double calories;
  final int durationSeconds;

  /// 'walking', 'running' o 'still'
  final String predominantActivity;

  @override
  List<Object> get props => [
        steps,
        calories,
        durationSeconds,
        predominantActivity,
      ];
}

class StepCounterState extends Equatable {
  const StepCounterState({
    this.tracking = false,
    this.data,
    this.permissionDenied = false,
    this.elapsedSeconds = 0,
    this.pendingSummary,
  });

  final bool tracking;
  final StepData? data;
  final bool permissionDenied;
  final int elapsedSeconds;
  final StepSessionSummary? pendingSummary;

  StepCounterState copyWith({
    bool? tracking,
    StepData? data,
    bool? permissionDenied,
    int? elapsedSeconds,
    StepSessionSummary? pendingSummary,
    bool clearPendingSummary = false,
  }) {
    return StepCounterState(
      tracking: tracking ?? this.tracking,
      data: data ?? this.data,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      pendingSummary: clearPendingSummary
          ? null
          : (pendingSummary ?? this.pendingSummary),
    );
  }

  @override
  List<Object?> get props => [
        tracking,
        data,
        permissionDenied,
        elapsedSeconds,
        pendingSummary,
      ];
}

/// Cuenta pasos en tiempo real con respuesta inmediata paso a paso.
class StepCounterCubit extends Cubit<StepCounterState> {
  StepCounterCubit({required AccelerometerSource source})
      : _source = source,
        super(const StepCounterState());

  final AccelerometerSource _source;

  static final DetectionConfig _liveStepConfig =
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
  StableValueDebouncer<MovementActivity>? _debouncer;
  StreamSubscription<MotionSample>? _subscription;
  Timer? _clockTimer;

  MovementActivity _activity = MovementActivity.still;
  DateTime? _sessionStart;
  final Map<MovementActivity, int> _activitySamples = {
    MovementActivity.still: 0,
    MovementActivity.walking: 0,
    MovementActivity.running: 0,
  };

  Future<void> start() async {
    if (state.tracking) return;

    final granted = await _source.requestPermission();
    if (!granted) {
      emit(state.copyWith(permissionDenied: true));
      return;
    }

    _analyzer = MotionAnalyzer(config: _liveStepConfig);
    _debouncer = StableValueDebouncer<MovementActivity>(
      hold: _liveStepConfig.debounceHold,
    );
    _activity = MovementActivity.still;
    _sessionStart = DateTime.now();
    _activitySamples[MovementActivity.still] = 0;
    _activitySamples[MovementActivity.walking] = 0;
    _activitySamples[MovementActivity.running] = 0;

    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!state.tracking || _sessionStart == null) return;
      final elapsed = DateTime.now().difference(_sessionStart!).inSeconds;
      if (elapsed != state.elapsedSeconds) {
        emit(state.copyWith(elapsedSeconds: elapsed));
      }
    });

    _subscription = _source.samples.listen(_onSample);
    emit(
      state.copyWith(
        tracking: true,
        permissionDenied: false,
        elapsedSeconds: 0,
        data: _buildData(0),
        clearPendingSummary: true,
      ),
    );
  }

  Future<void> stop() async {
    if (!state.tracking) return;

    await _subscription?.cancel();
    _subscription = null;
    _clockTimer?.cancel();
    _clockTimer = null;

    final start = _sessionStart;
    final durationSeconds = start == null
        ? state.elapsedSeconds
        : DateTime.now().difference(start).inSeconds;
    final currentData = state.data ?? _buildData(0);

    final summary = StepSessionSummary(
      steps: currentData.stepCount,
      calories: currentData.estimatedCalories,
      durationSeconds: durationSeconds < 1 ? 1 : durationSeconds,
      predominantActivity: _resolvePredominantActivity(),
    );

    emit(
      state.copyWith(
        tracking: false,
        elapsedSeconds: durationSeconds,
        pendingSummary: summary,
      ),
    );
  }

  void clearPendingSummary() {
    emit(state.copyWith(clearPendingSummary: true));
  }

  void _onSample(MotionSample sample) {
    final analyzer = _analyzer;
    final debouncer = _debouncer;
    if (analyzer == null || debouncer == null) return;

    final frame = analyzer.analyze(sample);
    _activitySamples[frame.activity] =
        (_activitySamples[frame.activity] ?? 0) + 1;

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

  String _resolvePredominantActivity() {
    final walking = _activitySamples[MovementActivity.walking] ?? 0;
    final running = _activitySamples[MovementActivity.running] ?? 0;
    if (running > walking && running > 0) return 'running';
    if (walking > 0) return 'walking';
    return 'still';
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
    _clockTimer?.cancel();
    return super.close();
  }
}