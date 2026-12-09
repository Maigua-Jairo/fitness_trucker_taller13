import '../config/detection_config.dart';

/// Detecta caídas con dos fases consecutivas:
/// 1) Caída libre: magnitud muy baja sostenida (≥ freeFallMinDuration).
/// 2) Impacto: magnitud alta dentro de impactWindow tras la caída libre.
/// Correr produce impactos fuertes pero NO caída libre, por eso reduce falsos positivos.
class FallDetector {
  FallDetector({this.config = DetectionConfig.defaults});

  final DetectionConfig config;

  DateTime? _freeFallStart;
  DateTime? _lastLowAt;
  DateTime? _armedAt;
  DateTime? _lastFallAt;

  /// Devuelve true solo en la muestra donde se confirma la caída.
  bool analyze(double rawMagnitude, DateTime t) {
    // Fase 1: caída libre
    if (rawMagnitude < config.freeFallThreshold) {
      _freeFallStart ??= t;
      _lastLowAt = t;
    } else if (_freeFallStart != null) {
      final duration = _lastLowAt!.difference(_freeFallStart!);
      if (duration >= config.freeFallMinDuration) {
        _armedAt = t;
      }
      _freeFallStart = null;
      _lastLowAt = null;
    }

    // Expirar el armado si el impacto no llega a tiempo
    if (_armedAt != null && t.difference(_armedAt!) > config.impactWindow) {
      _armedAt = null;
    }

    // Fase 2: impacto
    if (_armedAt != null && rawMagnitude >= config.impactThreshold) {
      _armedAt = null;
      final cooledDown = _lastFallAt == null ||
          t.difference(_lastFallAt!) >= config.fallCooldown;
      if (cooledDown) {
        _lastFallAt = t;
        return true;
      }
    }
    return false;
  }
}
