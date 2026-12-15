import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/sensors/accel_sample.dart';
import '../../../../core/sensors/motion_sensor_datasource.dart';
import '../../../../core/sensors/step_detector.dart';
import '../../../history/domain/entities/activity_record.dart';
import '../../../history/domain/services/calorie_estimator.dart';

enum StepStatus { idle, starting, active, permissionDenied }

class StepCounterState extends Equatable {
  final StepStatus status;
  final int steps;

  /// Pasos por minuto en los últimos 6 s.
  final double cadence;
  final DateTime? startedAt;
  final Duration elapsed;

  /// Distancia estimada (pasos × longitud de zancada).
  final double distanceMeters;

  /// Pasos dados a ritmo de carrera (≥ 140 pasos/min).
  final int runningSteps;

  const StepCounterState({
    this.status = StepStatus.idle,
    this.steps = 0,
    this.cadence = 0,
    this.startedAt,
    this.elapsed = Duration.zero,
    this.distanceMeters = 0,
    this.runningSteps = 0,
  });

  bool get isActive => status == StepStatus.active;
  bool get canSave => !isActive && steps > 0 && startedAt != null;

  /// Etiqueta según la cadencia actual.
  String get paceLabel {
    if (!isActive || cadence < 20) return 'Quieto';
    if (cadence >= StepCounterCubit.runningCadence) return 'Corriendo';
    return 'Caminando';
  }

  StepCounterState copyWith({
    StepStatus? status,
    int? steps,
    double? cadence,
    DateTime? startedAt,
    Duration? elapsed,
    double? distanceMeters,
    int? runningSteps,
  }) {
    return StepCounterState(
      status: status ?? this.status,
      steps: steps ?? this.steps,
      cadence: cadence ?? this.cadence,
      startedAt: startedAt ?? this.startedAt,
      elapsed: elapsed ?? this.elapsed,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      runningSteps: runningSteps ?? this.runningSteps,
    );
  }

  @override
  List<Object?> get props => [
    status,
    steps,
    cadence,
    startedAt,
    elapsed,
    distanceMeters,
    runningSteps,
  ];
}

/// Contador de pasos con el plugin sensors_plus + [StepDetector].
///
/// Reemplaza al EventChannel nativo del taller, que contaba ~2 veces los
/// pasos reales (ver step_detector.dart).
class StepCounterCubit extends Cubit<StepCounterState> {
  /// Cadencia a partir de la cual se considera carrera.
  static const double runningCadence = 140;

  /// Longitud de zancada aproximada (m) caminando y corriendo.
  static const double walkStride = 0.72;
  static const double runStride = 1.05;

  final MotionSensorDataSource sensors;
  final StepDetector _detector;

  StreamSubscription<AccelSample>? _sub;
  Timer? _ticker;

  StepCounterCubit(this.sensors, {StepDetector? detector})
    : _detector = detector ?? StepDetector(),
      super(const StepCounterState());

  Future<void> start() async {
    if (state.isActive || state.status == StepStatus.starting) return;
    emit(state.copyWith(status: StepStatus.starting));

    final granted = await sensors.requestPermissions();
    if (isClosed) return;
    if (!granted) {
      emit(state.copyWith(status: StepStatus.permissionDenied));
      return;
    }

    _detector.reset();
    emit(
      StepCounterState(status: StepStatus.active, startedAt: DateTime.now()),
    );

    _sub = sensors.accelerometer.listen(_onSample);
    // Refresco de cronómetro y cadencia 2 veces por segundo
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (isClosed || !state.isActive) return;
      final now = DateTime.now();
      emit(
        state.copyWith(
          cadence: _detector.cadence(now),
          elapsed: now.difference(state.startedAt!),
        ),
      );
    });
  }

  void _onSample(AccelSample s) {
    if (!_detector.addSample(s)) return;
    final now = s.time;
    final cadence = _detector.cadence(now);
    final running = cadence >= runningCadence;
    emit(
      state.copyWith(
        steps: _detector.count,
        cadence: cadence,
        runningSteps: state.runningSteps + (running ? 1 : 0),
        distanceMeters:
            state.distanceMeters + (running ? runStride : walkStride),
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
        status: StepStatus.idle,
        cadence: 0,
        elapsed: start == null ? null : DateTime.now().difference(start),
      ),
    );
  }

  void reset() {
    if (state.isActive) {
      _detector.reset();
      emit(
        StepCounterState(status: StepStatus.active, startedAt: DateTime.now()),
      );
    } else {
      emit(const StepCounterState());
    }
  }

  /// Borrador del registro para el historial.
  ActivityRecord buildDraft() {
    final share = state.steps == 0 ? 0 : state.runningSteps / state.steps;
    final type = share >= 0.7
        ? ActivityType.running
        : share <= 0.3
        ? ActivityType.walking
        : ActivityType.mixed;
    return ActivityRecord(
      title: 'Contador de pasos',
      type: type,
      source: RecordSource.steps,
      startedAt: state.startedAt ?? DateTime.now(),
      duration: state.elapsed,
      steps: state.steps,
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
