import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/activity_record.dart';
import '../cubit/history_cubit.dart';

const _primary = Color(0xFF6366F1);

String _labelFor(String type) {
  switch (type) {
    case 'walking':
      return 'Caminata';
    case 'running':
      return 'Carrera';
    default:
      return 'Reposo';
  }
}

IconData _iconFor(String type) {
  switch (type) {
    case 'walking':
      return Icons.directions_walk;
    case 'running':
      return Icons.directions_run;
    default:
      return Icons.accessibility_new;
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de actividad'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Nuevo'),
        onPressed: () => _openForm(context),
      ),
      body: BlocBuilder<HistoryCubit, HistoryState>(
        builder: (context, state) {
          if (state.status == HistoryStatus.loading && state.records.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          return Column(
            children: [
              if (state.status == HistoryStatus.error && state.message != null)
                Container(
                  width: double.infinity,
                  color: Colors.red.shade50,
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    state.message!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              Expanded(
                child: state.records.isEmpty
                    ? const Center(child: Text('Aún no hay registros'))
                    : RefreshIndicator(
                        onRefresh: () => context.read<HistoryCubit>().load(),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: state.records.length,
                          itemBuilder: (context, index) {
                            final record = state.records[index];
                            return _RecordTile(
                              record: record,
                              onEdit: () => _openForm(context, existing: record),
                              onDelete: () => _confirmDelete(context, record),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openForm(BuildContext context, {ActivityRecord? existing}) async {
    final cubit = context.read<HistoryCubit>();
    final result = await showDialog<ActivityRecord>(
      context: context,
      builder: (_) => _RecordFormDialog(existing: existing),
    );
    if (result != null) {
      await cubit.save(result);
    }
  }

  Future<void> _confirmDelete(BuildContext context, ActivityRecord record) async {
    final cubit = context.read<HistoryCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar registro?'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true && record.id != null) {
      await cubit.remove(record.id!);
    }
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.record,
    required this.onEdit,
    required this.onDelete,
  });

  final ActivityRecord record;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final date = record.createdAt?.toLocal();
    final dateText = date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')}/'
            '${date.month.toString().padLeft(2, '0')}/${date.year} '
            '${date.hour.toString().padLeft(2, '0')}:'
            '${date.minute.toString().padLeft(2, '0')}';

    final minutes = (record.durationSeconds / 60).round();
    final km = (record.distanceMeters / 1000).toStringAsFixed(2);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(_iconFor(record.activityType), color: _primary, size: 32),
        title: Text(
          '${_labelFor(record.activityType)} · ${record.steps} pasos',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '$km km · $minutes min · ${record.calories.toStringAsFixed(1)} cal\n$dateText',
        ),
        isThreeLine: true,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: const Icon(Icons.edit, color: _primary),
              tooltip: 'Editar',
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Eliminar',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

/// Formulario de creación y edición.
/// Devuelve un ActivityRecord al guardar, o null si se cancela.
class _RecordFormDialog extends StatefulWidget {
  const _RecordFormDialog({this.existing});

  final ActivityRecord? existing;

  @override
  State<_RecordFormDialog> createState() => _RecordFormDialogState();
}

class _RecordFormDialogState extends State<_RecordFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late String _type;
  late final TextEditingController _steps;
  late final TextEditingController _distanceKm;
  late final TextEditingController _minutes;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.activityType ?? 'walking';
    _steps = TextEditingController(text: e?.steps.toString() ?? '');
    _distanceKm = TextEditingController(
      text: e == null ? '' : (e.distanceMeters / 1000).toStringAsFixed(2),
    );
    _minutes = TextEditingController(
      text: e == null ? '' : (e.durationSeconds / 60).round().toString(),
    );
  }

  @override
  void dispose() {
    _steps.dispose();
    _distanceKm.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final steps = int.parse(_steps.text);
    final record = ActivityRecord(
      id: widget.existing?.id,
      createdAt: widget.existing?.createdAt,
      activityType: _type,
      steps: steps,
      distanceMeters: double.parse(_distanceKm.text.replaceAll(',', '.')) * 1000,
      durationSeconds: int.parse(_minutes.text) * 60,
      calories: steps * 0.04, // misma fórmula que StepData
    );
    Navigator.of(context).pop(record);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;

    return AlertDialog(
      title: Text(isEdit ? 'Editar registro' : 'Nuevo registro'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Actividad'),
                items: const [
                  DropdownMenuItem(value: 'walking', child: Text('Caminata')),
                  DropdownMenuItem(value: 'running', child: Text('Carrera')),
                  DropdownMenuItem(value: 'still', child: Text('Reposo')),
                ],
                onChanged: (value) => setState(() => _type = value ?? _type),
              ),
              TextFormField(
                controller: _steps,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Pasos'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return (n == null || n < 0) ? 'Ingresa un entero mayor o igual a 0' : null;
                },
              ),
              TextFormField(
                controller: _distanceKm,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Distancia (km)'),
                validator: (v) {
                  final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                  return (n == null || n < 0) ? 'Ingresa un número mayor o igual a 0' : null;
                },
              ),
              TextFormField(
                controller: _minutes,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Duración (min)'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return (n == null || n <= 0) ? 'Ingresa un entero mayor a 0' : null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}