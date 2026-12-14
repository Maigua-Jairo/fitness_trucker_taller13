import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/datasources/gps_datasource.dart';
import '../../domain/entities/location_point.dart';

class RouteTrackingState extends Equatable {
  const RouteTrackingState({
    this.isTracking = false,
    this.points = const [],
    this.statusMessage = 'Presiona Iniciar para registrar tu recorrido',
    this.startTime,
    this.endTime,
  });

  final bool isTracking;
  final List<LocationPoint> points;
  final String statusMessage;
  final DateTime? startTime;
  final DateTime? endTime;

  double get totalDistanceMeters {
    if (points.length < 2) return 0;
    double distance = 0;
    for (int i = 1; i < points.length; i++) {
      distance += points[i - 1].distanceTo(points[i]);
    }
    return distance;
  }

  double get distanceKm => totalDistanceMeters / 1000;

  Duration get duration {
    final start = startTime;
    if (start == null) return Duration.zero;
    final end = endTime ?? DateTime.now();
    return end.difference(start);
  }

  double get averageSpeedKmh {
    final hours = duration.inSeconds / 3600;
    if (hours <= 0) return 0;
    return distanceKm / hours;
  }

  double get estimatedCalories => distanceKm * 60;

  RouteTrackingState copyWith({
    bool? isTracking,
    List<LocationPoint>? points,
    String? statusMessage,
    DateTime? startTime,
    DateTime? endTime,
    bool clearEndTime = false,
  }) {
    return RouteTrackingState(
      isTracking: isTracking ?? this.isTracking,
      points: points ?? this.points,
      statusMessage: statusMessage ?? this.statusMessage,
      startTime: startTime ?? this.startTime,
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
    );
  }

  @override
  List<Object?> get props => [
        isTracking,
        points,
        statusMessage,
        startTime,
        endTime,
      ];
}

class RouteTrackingCubit extends Cubit<RouteTrackingState> {
  RouteTrackingCubit({required GpsDataSource dataSource})
      : _dataSource = dataSource,
        super(const RouteTrackingState());

  final GpsDataSource _dataSource;
  StreamSubscription<LocationPoint>? _subscription;

  Future<void> toggleTracking() async {
    if (state.isTracking) {
      await stopTracking();
    } else {
      await startTracking();
    }
  }

  Future<void> startTracking() async {
    if (state.isTracking) return;

    final hasPermission = await _dataSource.requestPermissions();
    if (!hasPermission) {
      emit(state.copyWith(statusMessage: 'Permisos de ubicación denegados'));
      return;
    }

    final gpsEnabled = await _dataSource.isGpsEnabled();
    if (!gpsEnabled) {
      emit(state.copyWith(statusMessage: 'Activa el GPS del dispositivo'));
      return;
    }

    final now = DateTime.now();
    emit(
      RouteTrackingState(
        isTracking: true,
        points: const [],
        statusMessage: 'Buscando señal GPS...',
        startTime: now,
      ),
    );

    _subscription = _dataSource.locationStream.listen(
      (point) {
        debugPrint(
          'GPS: ${point.latitude}, ${point.longitude}, acc=${point.accuracy}m',
        );

        final currentPoints = state.points;
        if (currentPoints.isEmpty) {
          final updated = [point];
          emit(
            state.copyWith(
              points: updated,
              statusMessage: 'Rastreando ruta · 1 punto registrado',
            ),
          );
          return;
        }

        final distance = currentPoints.last.distanceTo(point);
        final minDelta = point.accuracy <= 15 ? 1.0 : 2.0;
        if (distance >= minDelta) {
          final updated = [...currentPoints, point];
          emit(
            state.copyWith(
              points: updated,
              statusMessage:
                  'Rastreando ruta · ${updated.length} puntos registrados',
            ),
          );
        }
      },
      onError: (Object error) {
        debugPrint('GPS Error: $error');
        emit(
          state.copyWith(
            isTracking: false,
            endTime: DateTime.now(),
            statusMessage: 'Error de ubicación: $error',
          ),
        );
      },
    );
  }

  Future<void> stopTracking() async {
    if (!state.isTracking) return;

    await _subscription?.cancel();
    _subscription = null;

    emit(
      state.copyWith(
        isTracking: false,
        endTime: DateTime.now(),
        statusMessage: 'Ruta finalizada',
      ),
    );
  }

  void reset() {
    if (state.isTracking) return;
    emit(const RouteTrackingState());
  }

  @override
  Future<void> close() async {
    await _subscription?.cancel();
    return super.close();
  }
}