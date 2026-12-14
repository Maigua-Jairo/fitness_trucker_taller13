import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/movement_activity.dart';
import '../cubit/activity_monitor_cubit.dart';
import '../widgets/diagnostics_panel.dart';

class ActivityMonitorPage extends StatelessWidget {
  const ActivityMonitorPage({super.key});

  @override
  Widget build(BuildContext context) {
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
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detector de actividad'),
          backgroundColor: const Color(0xFF6366F1),
          foregroundColor: Colors.white,
        ),
        body: BlocBuilder<ActivityMonitorCubit, ActivityMonitorState>(
          builder: (context, state) {
            final cubit = context.read<ActivityMonitorCubit>();
            final activity = state.activity;

            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    elevation: 4,
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(
                            _iconFor(activity),
                            size: 96,
                            color: const Color(0xFF6366F1),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            activity?.label ??
                                (state.monitoring
                                    ? 'Detectando...'
                                    : 'Detenido'),
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () =>
                        state.monitoring ? cubit.stop() : cubit.start(),
                    icon:
                        Icon(state.monitoring ? Icons.stop : Icons.play_arrow),
                    label: Text(state.monitoring ? 'Detener' : 'Iniciar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          state.monitoring ? Colors.red : Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                  const SizedBox(height: 16),
                  DiagnosticsPanel(diagnostics: state.diagnostics),
                  if (state.permissionDenied) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Permiso de actividad física denegado. '
                      'Actívalo en Ajustes para usar el detector.',
                      style: TextStyle(color: Colors.red),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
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
        return Icons.hourglass_empty;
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
    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded,
          color: Colors.orange, size: 40),
      title: const Text('¿Estás bien?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Detectamos señales de una posible caída. Confirma que estás bien.',
          ),
          if (_showSecondaryMessage) ...[
            const SizedBox(height: 12),
            const Text(
              'No has respondido. Por favor, confirma que te encuentras bien.',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.red,
              ),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Estoy bien'),
        ),
      ],
    );
  }
}
