import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../history/domain/entities/activity_record.dart';
import '../../../history/domain/services/calorie_estimator.dart';
import '../../data/datasources/gps_datasource.dart';
import '../../domain/entities/location_point.dart';

enum TrackingStatus { idle, preparing, tracking, blocked }

class TrackingState extends Equatable {
  final TrackingStatus status;
  final List<LocationPoint> points;
  final double distanceMeters;
  final DateTime? startedAt;
  final Duration elapsed;

  /// Velocidad actual (m/s).
  final double speed;

  /// Por qué no se pudo iniciar (servicio apagado, permiso denegado...).
  final GpsReadiness? problem;

  const TrackingState({
    this.status = TrackingStatus.idle,
    this.points = const [],
    this.distanceMeters = 0,
    this.startedAt,
    this.elapsed = Duration.zero,
    this.speed = 0,
    this.problem,
  });

  bool get isTracking => status == TrackingStatus.tracking;
  bool get canSave =>
      !isTracking && startedAt != null && elapsed.inSeconds >= 5;

  double get averageSpeed =>
      elapsed.inSeconds == 0 ? 0 : distanceMeters / elapsed.inSeconds;

  TrackingState copyWith({
    TrackingStatus? status,
    List<LocationPoint>? points,
    double? distanceMeters,
    DateTime? startedAt,
    Duration? elapsed,
    double? speed,
    GpsReadiness? problem,
  }) {
    return TrackingState(
      status: status ?? this.status,
      points: points ?? this.points,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      startedAt: startedAt ?? this.startedAt,
      elapsed: elapsed ?? this.elapsed,
      speed: speed ?? this.speed,
      problem: problem,
    );
  }

  @override
  List<Object?> get props => [
    status,
    points,
    distanceMeters,
    startedAt,
    elapsed,
    speed,
    problem,
  ];
}

/// Rastreo de ruta con geolocator.
class TrackingCubit extends Cubit<TrackingState> {
  /// Puntos con peor precisión que esto se ignoran (evita "saltos" del GPS
  /// que sumarían distancia falsa estando quieto).
  static const double maxAccuracyMeters = 25;

  /// Por encima de esta velocidad media se considera carrera (~8 km/h).
  static const double runningSpeed = 2.2;

  final GpsDataSource gps;
  StreamSubscription<LocationPoint>? _sub;
  Timer? _ticker;

  TrackingCubit(this.gps) : super(const TrackingState());

  Future<void> start() async {
    if (state.isTracking || state.status == TrackingStatus.preparing) return;
    emit(state.copyWith(status: TrackingStatus.preparing));

    final readiness = await gps.prepare();
    if (isClosed) return;
    if (readiness != GpsReadiness.ready) {
      emit(state.copyWith(status: TrackingStatus.blocked, problem: readiness));
      return;
    }

    emit(
      TrackingState(status: TrackingStatus.tracking, startedAt: DateTime.now()),
    );

    _sub = gps.track().listen(
      _onPoint,
      onError: (Object _) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: TrackingStatus.blocked,
              problem: GpsReadiness.serviceDisabled,
            ),
          );
        }
      },
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed || !state.isTracking) return;
      emit(
        state.copyWith(elapsed: DateTime.now().difference(state.startedAt!)),
      );
    });
  }

  void _onPoint(LocationPoint p) {
    if (p.accuracy > maxAccuracyMeters) return;
    final points = state.points;
    final added = points.isEmpty ? 0.0 : points.last.distanceTo(p);
    // Moverse menos que la precisión del GPS es ruido, no distancia real
    if (points.isNotEmpty && added < p.accuracy * 0.5) {
      emit(state.copyWith(speed: p.speed));
      return;
    }
    emit(
      state.copyWith(
        points: [...points, p],
        distanceMeters: state.distanceMeters + added,
        speed: p.speed,
      ),
    );
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _ticker?.cancel();
    _ticker = null;
    if (isClosed) return;
    final start = state.startedAt;
    emit(
      state.copyWith(
        status: TrackingStatus.idle,
        speed: 0,
        elapsed: start == null ? null : DateTime.now().difference(start),
      ),
    );
  }

  void reset() => emit(const TrackingState());

  Future<void> openSettings() async {
    if (state.problem == GpsReadiness.serviceDisabled) {
      await gps.openLocationSettings();
    } else {
      await gps.openAppSettings();
    }
  }

  ActivityRecord buildDraft() {
    final type = state.averageSpeed >= runningSpeed
        ? ActivityType.running
        : ActivityType.walking;
    return ActivityRecord(
      title: 'Ruta GPS',
      type: type,
      source: RecordSource.gps,
      startedAt: state.startedAt ?? DateTime.now(),
      duration: state.elapsed,
      distanceMeters: state.distanceMeters.roundToDouble(),
      calories: CalorieEstimator.estimate(type, state.elapsed),
    );
  }

  @override
  Future<void> close() async {
    await _sub?.cancel();
    _ticker?.cancel();
    return super.close();
  }
}
