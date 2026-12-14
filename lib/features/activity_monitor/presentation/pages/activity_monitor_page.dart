import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../steps/presentation/cubit/step_counter_cubit.dart';
import '../../domain/entities/movement_activity.dart';
import '../cubit/activity_monitor_cubit.dart';
import '../widgets/diagnostics_panel.dart';

class ActivityMonitorPage extends StatelessWidget {
  const ActivityMonitorPage({super.key});

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D0D0D);
    const surface = Color(0xFF1A1A1A);
    const lime = Color(0xFFBFF205);
    const orange = Color(0xFFF28705);
    const red = Color(0xFFF23005);

    final stepsActive = context.select<StepCounterCubit, bool>(
      (cubit) => cubit.state.tracking,
    );

    return BlocListener<ActivityMonitorCubit, ActivityMonitorState>(
      listenWhen: (previous, current) =>
          current.fallEventId != previous.fallEventId,
      listener: (context, state) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => const FallAlertDialog(),
        );
      },
      child: BlocBuilder<ActivityMonitorCubit, ActivityMonitorState>(
        builder: (context, state) {
          final cubit = context.read<ActivityMonitorCubit>();
          final activity = state.activity;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (stepsActive) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: orange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: orange),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.info_outline, color: orange),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'El contador de pasos está activo. Detén los pasos primero para iniciar el detector con voz.',
                            style: TextStyle(color: Colors.white, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                Card(
                  color: surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(color: Color(0xFF2A2A2A)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 28,
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: background,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: state.monitoring ? lime : Colors.white24,
                              width: 3,
                            ),
                          ),
                          child: Icon(
                            _iconFor(activity),
                            size: 64,
                            color: state.monitoring ? lime : Colors.white54,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          activity?.label ??
                              (state.monitoring
                                  ? 'Detectando...'
                                  : 'Voz en espera'),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Anuncios de voz en tiempo real y alerta de caídas',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: stepsActive && !state.monitoring
                      ? null
                      : () => state.monitoring ? cubit.stop() : cubit.start(),
                  icon: Icon(state.monitoring ? Icons.stop : Icons.record_voice_over),
                  label: Text(
                    state.monitoring
                        ? 'Detener asistente de voz'
                        : 'Iniciar asistente de voz',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: state.monitoring ? red : lime,
                    foregroundColor:
                        state.monitoring ? Colors.white : background,
                    disabledBackgroundColor: const Color(0xFF262626),
                    disabledForegroundColor: Colors.white38,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                DiagnosticsPanel(diagnostics: state.diagnostics),
                if (state.permissionDenied) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Permiso de actividad física denegado. '
                    'Actívalo en Ajustes para usar el detector.',
                    style: TextStyle(color: red),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  IconData _iconFor(MovementActivity? activity) {
    switch (activity) {
      case MovementActivity.still:
        return Icons.accessibility_new;
      case MovementActivity.walking:
        return Icons.directions_walk;
      case MovementActivity.running:
        return Icons.directions_run;
      case null:
        return Icons.record_voice_over;
    }
  }
}

/// Diálogo de caída: aparece de inmediato. A los 15 s, si no hay respuesta,
/// muestra el mensaje secundario de confirmación.
class FallAlertDialog extends StatefulWidget {
  const FallAlertDialog({super.key});

  @override
  State<FallAlertDialog> createState() => _FallAlertDialogState();
}

class _FallAlertDialogState extends State<FallAlertDialog> {
  Timer? _timer;
  bool _showSecondaryMessage = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => _showSecondaryMessage = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const orange = Color(0xFFF28705);
    const red = Color(0xFFF23005);
    const lime = Color(0xFFBFF205);

    return AlertDialog(
      icon: const Icon(
        Icons.warning_amber_rounded,
        color: orange,
        size: 44,
      ),
      title: const Text('¿Estás bien?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Detectamos señales de una posible caída. Confirma que estás bien.',
            style: TextStyle(color: Colors.white70),
          ),
          if (_showSecondaryMessage) ...[
            const SizedBox(height: 12),
            const Text(
              'No has respondido. Por favor, confirma que te encuentras bien.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: red,
              ),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: lime,
            foregroundColor: const Color(0xFF0D0D0D),
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Estoy bien',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}