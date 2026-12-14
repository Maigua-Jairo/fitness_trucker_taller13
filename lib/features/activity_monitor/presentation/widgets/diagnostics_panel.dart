import 'package:flutter/material.dart';

import '../../domain/config/detection_config.dart';
import '../../domain/entities/motion_sample.dart';

class DiagnosticsPanel extends StatelessWidget {
  const DiagnosticsPanel({super.key, required this.diagnostics});

  final MotionDiagnostics? diagnostics;

  @override
  Widget build(BuildContext context) {
    final d = diagnostics;
    if (d == null) return const SizedBox.shrink();

    const cfg = DetectionConfig.defaults;
    final interval = d.averageInterval == null
        ? '—'
        : '${d.averageInterval!.toStringAsFixed(2)} s';

    return Card(
      color: Colors.grey.shade100,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontSize: 13,
            color: Colors.black87,
            fontFamily: 'monospace',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DIAGNÓSTICO (solo calibración)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text('Muestras/s: ${d.sampleRate}'),
              Text('Pasos detectados: ${d.totalSteps}'),
              Text('Magnitud bruta: ${d.rawMagnitude.toStringAsFixed(1)} m/s²'),
              Text(
                'Pico 3 s: ${d.peakRaw.toStringAsFixed(1)} '
                'm/s² [impacto ${cfg.impactThreshold}]',
              ),
              Text(
                'RMS lineal: ${d.rms.toStringAsFixed(2)} '
                '[quieto ${cfg.stillRms}]',
              ),
              Text(
                'Umbral de paso: ${cfg.stepThreshold} m/s² '
                '[conteo tras ${cfg.stepSequenceConfirmationCount} pasos '
                'regulares; correr: ${cfg.minimumStepsForRunning}; '
                'caminar: ${cfg.minimumStepsForClassification}]',
              ),
              Text(
                'Intervalo pasos: $interval '
                '[correr ≤ ${cfg.fastRunningIntervalSeconds.toStringAsFixed(2)} s; '
                'o ≤ ${cfg.runningMaxIntervalSeconds.toStringAsFixed(2)} s '
                'con RMS ≥ ${cfg.runningMinRms}]',
              ),
              Text(
                'Caída: < ${cfg.freeFallThreshold} m/s² por '
                '${cfg.freeFallMinDuration.inMilliseconds} ms; '
                'impacto ≥ ${cfg.impactThreshold} m/s²; '
                'espera ${cfg.fallCooldown.inSeconds} s',
              ),
              Text(
                'Estabilidad del estado: '
                '${cfg.debounceHold.inMilliseconds} ms',
              ),
              Text('Estado calculado: ${d.activity.label}'),
            ],
          ),
        ),
      ),
    );
  }
}
