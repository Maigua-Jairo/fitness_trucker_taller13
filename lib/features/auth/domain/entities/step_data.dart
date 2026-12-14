import 'package:equatable/equatable.dart';

/// Tipos de actividad detectados
enum ActivityType {
  stationary, // Quieto
  walking,    // Caminando
  running,    // Corriendo
}

/// Datos mostrados por el contador de pasos
class StepData extends Equatable {
  final int stepCount;
  final ActivityType activityType;
  final double magnitude;

  const StepData({
    required this.stepCount,
    required this.activityType,
    required this.magnitude,
  });

  /// Calorías estimadas (0.04 cal por paso)
  double get estimatedCalories => stepCount * 0.04;

  @override
  List<Object> get props => [stepCount, activityType, magnitude];
}