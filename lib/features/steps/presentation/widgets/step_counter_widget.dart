import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../auth/domain/entities/step_data.dart';
import '../../../history/domain/entities/activity_record.dart';
import '../../../history/presentation/cubit/history_cubit.dart';
import '../../../tracking/presentation/cubit/route_tracking_cubit.dart';
import '../cubit/step_counter_cubit.dart';

/// Widget principal de pasos con anillo de progreso y métricas en modo oscuro.
class StepCounterWidget extends StatelessWidget {
  const StepCounterWidget({super.key});

  static const int _dailyStepGoal = 6000;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D0D0D);
    const lime = Color(0xFFBFF205);
    const orange = Color(0xFFF28705);
    const red = Color(0xFFF23005);

    return MultiBlocListener(
      listeners: [
        BlocListener<StepCounterCubit, StepCounterState>(
          listenWhen: (previous, current) =>
              current.permissionDenied && !previous.permissionDenied,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Permisos de actividad física denegados',
                  style: TextStyle(color: Colors.white),
                ),
                backgroundColor: red,
              ),
            );
          },
        ),
        BlocListener<StepCounterCubit, StepCounterState>(
          listenWhen: (previous, current) =>
              current.pendingSummary != null &&
              current.pendingSummary != previous.pendingSummary,
          listener: (context, state) async {
            final summary = state.pendingSummary;
            if (summary == null) return;

            final routeCubit = context.read<RouteTrackingCubit>();
            final historyCubit = context.read<HistoryCubit>();
            final stepCubit = context.read<StepCounterCubit>();

            // Si el mapa GPS estaba activo, se detiene automáticamente
            if (routeCubit.state.isTracking) {
              await routeCubit.stopTracking();
            }

            final distanceMeters = routeCubit.state.totalDistanceMeters;
            stepCubit.clearPendingSummary();

            if (!context.mounted) return;
            await _showSaveSessionDialog(
              context: context,
              summary: summary,
              distanceMeters: distanceMeters,
              historyCubit: historyCubit,
            );
          },
        ),
      ],
      child: BlocBuilder<StepCounterCubit, StepCounterState>(
        builder: (context, state) {
          final routeState = context.watch<RouteTrackingCubit>().state;
          final cubit = context.read<StepCounterCubit>();
          final data = state.data;

          final steps = data?.stepCount ?? 0;
          final calories = data?.estimatedCalories ?? 0;
          final distanceKm = routeState.distanceKm;
          final minutes = (state.elapsedSeconds / 60).floor();
          final progress = (steps / _dailyStepGoal).clamp(0.0, 1.0);

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              children: [
                Text(
                  state.tracking ? 'SESIÓN ACTIVA' : 'LISTO PARA INICIAR',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: state.tracking ? lime : Colors.white54,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: 260,
                  height: 260,
                  child: CustomPaint(
                    painter: _StepRingPainter(progress: progress),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _formatSteps(steps),
                          style: const TextStyle(
                            fontSize: 52,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'PASOS',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 2,
                            color: Colors.white60,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Icon(
                          _getActivityIcon(data?.activityType),
                          size: 32,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _getActivityLabel(
                            data?.activityType,
                            state.tracking,
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.white60,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _metricItem(
                      icon: Icons.local_fire_department_outlined,
                      value: calories.toStringAsFixed(1),
                      unit: 'CAL',
                      accent: orange,
                    ),
                    _metricItem(
                      icon: Icons.route_outlined,
                      value: distanceKm.toStringAsFixed(2),
                      unit: 'KM',
                      accent: lime,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _metricItem(
                  icon: Icons.access_time,
                  value: '$minutes',
                  unit: 'MIN',
                  accent: const Color(0xFFF2CB05),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      if (state.tracking) {
                        await cubit.stop();
                      } else {
                        await cubit.start();
                      }
                    },
                    icon: Icon(
                      state.tracking ? Icons.stop : Icons.play_arrow,
                      size: 26,
                    ),
                    label: Text(
                      state.tracking ? 'Detener sesión' : 'Iniciar pasos',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: state.tracking ? red : lime,
                      foregroundColor:
                          state.tracking ? Colors.white : background,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showSaveSessionDialog({
    required BuildContext context,
    required StepSessionSummary summary,
    required double distanceMeters,
    required HistoryCubit historyCubit,
  }) async {
    const lime = Color(0xFFBFF205);
    const background = Color(0xFF0D0D0D);

    final activityLabel = switch (summary.predominantActivity) {
      'running' => 'Carrera',
      'walking' => 'Caminata',
      _ => 'Reposo',
    };

    final km = (distanceMeters / 1000).toStringAsFixed(2);
    final minutes = (summary.durationSeconds / 60).ceil();

    final shouldSave = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cloud_upload_outlined, color: lime),
            SizedBox(width: 10),
            Expanded(child: Text('¿Registrar estadísticas?')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Se guardarán los datos reales de tu sesión en Supabase:',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 14),
            _dialogRow('Actividad', activityLabel),
            _dialogRow('Pasos', '${summary.steps}'),
            _dialogRow('Distancia GPS', '$km km'),
            _dialogRow('Duración', '$minutes min (${summary.durationSeconds} s)'),
            _dialogRow('Calorías', '${summary.calories.toStringAsFixed(1)} cal'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Descartar',
              style: TextStyle(color: Colors.white60),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: lime,
              foregroundColor: background,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Guardar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (shouldSave != true || !context.mounted) return;

    final record = ActivityRecord(
      activityType: summary.predominantActivity,
      steps: summary.steps,
      distanceMeters: distanceMeters,
      durationSeconds: summary.durationSeconds,
      calories: summary.calories,
    );

    await historyCubit.save(record);

    if (!context.mounted) return;
    final failed = historyCubit.state.status == HistoryStatus.error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed
              ? (historyCubit.state.message ?? 'Error al guardar en Supabase')
              : 'Estadísticas registradas en el historial',
          style: TextStyle(
            color: failed ? Colors.white : background,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: failed ? const Color(0xFFF23005) : lime,
      ),
    );
  }

  Widget _dialogRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60)),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricItem({
    required IconData icon,
    required String value,
    required String unit,
    required Color accent,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: accent, size: 30),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.1,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
                color: Colors.white54,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _formatSteps(int steps) {
    final raw = steps.toString();
    final buffer = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      final remaining = raw.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(raw[i]);
    }
    return buffer.toString();
  }

  IconData _getActivityIcon(ActivityType? type) {
    switch (type) {
      case ActivityType.walking:
        return Icons.directions_walk;
      case ActivityType.running:
        return Icons.directions_run;
      case ActivityType.stationary:
        return Icons.accessibility_new;
      default:
        return Icons.directions_walk;
    }
  }

  String _getActivityLabel(ActivityType? type, bool tracking) {
    if (!tracking) return 'Detenido';
    switch (type) {
      case ActivityType.walking:
        return 'Caminando';
      case ActivityType.running:
        return 'Corriendo';
      case ActivityType.stationary:
        return 'Quieto';
      default:
        return 'Detectando...';
    }
  }
}

class _StepRingPainter extends CustomPainter {
  _StepRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const red = Color(0xFFF23005);
    const orange = Color(0xFFF28705);
    const yellow = Color(0xFFF2CB05);
    const lime = Color(0xFFBFF205);

    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 14.0;
    final radius = (size.width - strokeWidth) / 2;

    const startAngle = 135 * math.pi / 180;
    const sweepAngle = 270 * math.pi / 180;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = const Color(0xFF26120D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, trackPaint);

    final effectiveProgress = progress <= 0 ? 0.04 : progress;

    final sweepGradient = SweepGradient(
      startAngle: startAngle,
      endAngle: startAngle + sweepAngle,
      colors: const [red, orange, yellow, lime],
      stops: const [0.0, 0.35, 0.70, 1.0],
      transform: const GradientRotation(startAngle),
    );

    final progressPaint = Paint()
      ..shader = sweepGradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle * effectiveProgress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(_StepRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}