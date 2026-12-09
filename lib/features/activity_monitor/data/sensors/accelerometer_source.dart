import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../domain/entities/motion_sample.dart';

/// Envuelve sensors_plus y el permiso de actividad física.
class AccelerometerSource {
  /// Solicita el permiso antes de tocar el sensor.
  Future<bool> requestActivityPermission() async {
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }

  /// Stream de muestras cada ~20 ms (SensorInterval.gameInterval).
  /// Se usa el acelerómetro con gravedad: la caída la necesita.
  Stream<MotionSample> get samples {
    return accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).map(
      (event) => MotionSample(
        x: event.x,
        y: event.y,
        z: event.z,
        time: DateTime.now(),
      ),
    );
  }
}
