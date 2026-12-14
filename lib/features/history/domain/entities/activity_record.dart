import 'package:equatable/equatable.dart';

/// Un registro del historial de actividad física.
/// No conoce Supabase: el formato de la base vive en el data source.
class ActivityRecord extends Equatable {
  const ActivityRecord({
    this.id,
    required this.activityType,
    required this.steps,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.calories,
    this.createdAt,
  });

  /// Null mientras el registro no existe en la base.
  final String? id;

  /// 'walking', 'running' o 'still'
  final String activityType;
  final int steps;
  final double distanceMeters;
  final int durationSeconds;
  final double calories;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [
        id,
        activityType,
        steps,
        distanceMeters,
        durationSeconds,
        calories,
        createdAt,
      ];
}