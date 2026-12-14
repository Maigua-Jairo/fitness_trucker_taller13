import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/activity_record.dart';

/// Contrato del historial. El cubit depende de esto, no de Supabase.
abstract class ActivityRemoteDataSource {
  Future<List<ActivityRecord>> fetchAll();
  Future<void> insert(ActivityRecord record);
  Future<void> update(ActivityRecord record);
  Future<void> delete(String id);
}

class ActivityRemoteDataSourceImpl implements ActivityRemoteDataSource {
  static const _table = 'activity_records';

  Future<String>? _anonymousSignIn;

  /// Se obtiene en cada uso: si Supabase no está inicializado,
  /// el error llega al cubit y se muestra en pantalla, no al crear el objeto.
  SupabaseClient get _client => Supabase.instance.client;

  @override
  Future<List<ActivityRecord>> fetchAll() async {
    final client = _client;
    final userId = await _requireUserId(client);
    final rows = await client
        .from(_table)
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return rows.map(_fromRow).toList();
  }

  @override
  Future<void> insert(ActivityRecord record) async {
    final client = _client;
    final userId = await _requireUserId(client);
    await client.from(_table).insert({
      ..._toRow(record),
      'user_id': userId,
    });
  }

  @override
  Future<void> update(ActivityRecord record) async {
    final id = record.id;
    if (id == null) {
      throw ArgumentError.value(id, 'record.id', 'No puede ser null al editar');
    }

    final client = _client;
    final userId = await _requireUserId(client);
    await client
        .from(_table)
        .update(_toRow(record))
        .eq('id', id)
        .eq('user_id', userId);
  }

  @override
  Future<void> delete(String id) async {
    final client = _client;
    final userId = await _requireUserId(client);
    await client.from(_table).delete().eq('id', id).eq('user_id', userId);
  }

  Future<String> _requireUserId(SupabaseClient client) async {
    final currentUser = client.auth.currentUser;
    if (currentUser != null) return currentUser.id;

    final pendingSignIn = _anonymousSignIn ??= _createAnonymousSession(client);
    try {
      return await pendingSignIn;
    } finally {
      if (identical(_anonymousSignIn, pendingSignIn)) {
        _anonymousSignIn = null;
      }
    }
  }

  Future<String> _createAnonymousSession(SupabaseClient client) async {
    try {
      final response = await client.auth.signInAnonymously();
      final userId = response.user?.id;
      if (userId == null) {
        throw StateError('Supabase no devolvió el usuario anónimo');
      }
      return userId;
    } catch (error) {
      if (error.toString().contains('anonymous_provider_disabled')) {
        throw StateError(
          'Las sesiones anónimas están deshabilitadas en Supabase. '
          'En Authentication > Providers, habilita Anonymous.',
        );
      }
      rethrow;
    }
  }

  /// Fila de Supabase -> entidad del dominio
  ActivityRecord _fromRow(Map<String, dynamic> row) {
    return ActivityRecord(
      id: row['id'] as String,
      activityType: row['activity_type'] as String,
      steps: row['steps'] as int,
      distanceMeters: (row['distance_m'] as num).toDouble(),
      durationSeconds: row['duration_s'] as int,
      calories: (row['calories'] as num).toDouble(),
      createdAt: DateTime.parse(row['created_at'] as String),
    );
  }

  /// Entidad -> fila. No envía id ni created_at: los genera la base.
  Map<String, dynamic> _toRow(ActivityRecord record) {
    return {
      'activity_type': record.activityType,
      'steps': record.steps,
      'distance_m': record.distanceMeters,
      'duration_s': record.durationSeconds,
      'calories': record.calories,
    };
  }
}
