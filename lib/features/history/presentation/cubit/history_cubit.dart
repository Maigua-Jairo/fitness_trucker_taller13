import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/activity_remote_datasource.dart';
import '../../domain/entities/activity_record.dart';

enum HistoryStatus { loading, ready, error }

class HistoryState extends Equatable {
  const HistoryState({
    this.status = HistoryStatus.loading,
    this.records = const [],
    this.message,
  });

  final HistoryStatus status;
  final List<ActivityRecord> records;

  /// Solo se llena cuando status == error
  final String? message;

  @override
  List<Object?> get props => [status, records, message];
}

class HistoryCubit extends Cubit<HistoryState> {
  HistoryCubit({required ActivityRemoteDataSource dataSource})
      : _dataSource = dataSource,
        super(const HistoryState());

  final ActivityRemoteDataSource _dataSource;

  String _friendlyMessage(Object error, String action) {
    final details = error.toString();
    if (details.contains('anonymous_provider_disabled') ||
        details.contains('Las sesiones anónimas están deshabilitadas')) {
      return 'No se pudo $action: habilita "Anonymous sign-ins" en Supabase '
          '(Authentication > Providers).';
    }
    return 'No se pudo $action. Revisa tu conexión a Internet e intenta nuevamente.';
  }

  Future<void> load() async {
    emit(HistoryState(status: HistoryStatus.loading, records: state.records));
    try {
      final records = await _dataSource.fetchAll();
      emit(HistoryState(status: HistoryStatus.ready, records: records));
    } catch (e) {
      // Conserva la lista anterior para no perder lo que ya se veía
      emit(HistoryState(
        status: HistoryStatus.error,
        records: state.records,
        message: _friendlyMessage(e, 'cargar el historial'),
      ));
    }
  }

  /// Crea si no tiene id; actualiza si ya existe.
  Future<void> save(ActivityRecord record) async {
    try {
      if (record.id == null) {
        await _dataSource.insert(record);
      } else {
        await _dataSource.update(record);
      }
      await load();
    } catch (e) {
      emit(HistoryState(
        status: HistoryStatus.error,
        records: state.records,
        message: _friendlyMessage(e, 'guardar'),
      ));
    }
  }

  Future<void> remove(String id) async {
    try {
      await _dataSource.delete(id);
      await load();
    } catch (e) {
      emit(HistoryState(
        status: HistoryStatus.error,
        records: state.records,
        message: _friendlyMessage(e, 'eliminar'),
      ));
    }
  }
}