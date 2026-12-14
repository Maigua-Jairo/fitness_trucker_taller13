import 'package:flutter/material.dart';

import '../../domain/entities/motion_sample.dart';
import '../../domain/entities/movement_activity.dart';

class DiagnosticsPanel extends StatelessWidget {
  const DiagnosticsPanel({super.key, required this.diagnostics});

  final MotionDiagnostics? diagnostics;

  String _movementIntensity(double rms) {
    if (rms < 0.25) return 'Baja (en reposo)';
    if (rms < 1.10) return 'Moderada (caminata)';
    return 'Alta (trote / carrera)';
  }

  String _cadenceDescription(double? averageInterval) {
    if (averageInterval == null || averageInterval <= 0) {
      return 'Sin pasos continuos';
    }
    final stepsPerMinute = (60 / averageInterval).round();
    return '$stepsPerMinute pasos/min (cada ${averageInterval.toStringAsFixed(2)} s)';
  }

  Color _activityColor(MovementActivity activity) {
    switch (activity) {
      case MovementActivity.still:
        return const Color(0xFFF2CB05);
      case MovementActivity.walking:
        return const Color(0xFFBFF205);
      case MovementActivity.running:
        return const Color(0xFFF28705);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = diagnostics;
    if (d == null) return const SizedBox.shrink();

    const surface = Color(0xFF1A1A1A);
    const lime = Color(0xFFBFF205);

    return Card(
      color: surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF2A2A2A)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.analytics_outlined, color: lime, size: 20),
                SizedBox(width: 8),
                Text(
                  'Resumen en tiempo real',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const Divider(color: Color(0xFF2A2A2A), height: 20),
            _infoRow(
              icon: Icons.directions_run,
              label: 'Actividad detectada',
              value: d.activity.label,
              valueColor: _activityColor(d.activity),
            ),
            const SizedBox(height: 10),
            _infoRow(
              icon: Icons.tag,
              label: 'Pasos acumulados',
              value: '${d.totalSteps} pasos',
            ),
            const SizedBox(height: 10),
            _infoRow(
              icon: Icons.speed,
              label: 'Ritmo de paso',
              value: _cadenceDescription(d.averageInterval),
            ),
            const SizedBox(height: 10),
            _infoRow(
              icon: Icons.waves,
              label: 'Intensidad de movimiento',
              value: _movementIntensity(d.rms),
            ),
            const SizedBox(height: 10),
            _infoRow(
              icon: Icons.sensors,
              label: 'Frecuencia del sensor',
              value: '${d.sampleRate} lecturas/s',
              valueColor: Colors.white70,
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    Color valueColor = Colors.white,
  }) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.white54),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Colors.white70,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}