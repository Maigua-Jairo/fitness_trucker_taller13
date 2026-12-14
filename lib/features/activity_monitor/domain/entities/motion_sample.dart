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
    required this.rms,
    required this.averageInterval,
    required this.totalSteps,
  });

  final DateTime time;
  final double rawMagnitude;
  final MovementActivity activity;

  /// RMS de la aceleración lineal en la ventana configurada.
  final double rms;

  /// Promedio de intervalos entre pasos (s). Null si hay menos de 2 pasos.
  final double? averageInterval;

  /// Total de pasos desde que se creó el analizador.
  final int totalSteps;
}

/// Datos que se muestran en pantalla durante la calibración
class MotionDiagnostics {
  const MotionDiagnostics({
    required this.sampleRate,
    required this.totalSteps,
    required this.rawMagnitude,
    required this.peakRaw,
    required this.rms,
    required this.averageInterval,
    required this.activity,
  });

  /// Muestras recibidas en el último segundo
  final int sampleRate;
  final int totalSteps;
  final double rawMagnitude;

  /// Máximo de la magnitud bruta en los últimos 3 s
  final double peakRaw;
  final double rms;
  final double? averageInterval;
  final MovementActivity activity;
}