import 'movement_activity.dart';

/// Una lectura cruda del acelerómetro (m/s², con gravedad)
class MotionSample {
  const MotionSample({
    required this.x,
    required this.y,
    required this.z,
    required this.time,
  });

  final double x;
  final double y;
  final double z;
  final DateTime time;
}

/// Resultado del análisis de una muestra
class MotionFrame {
  const MotionFrame({
    required this.time,
    required this.rawMagnitude,
    required this.activity,
  });

  final DateTime time;
  final double rawMagnitude;
  final MovementActivity activity;
}
