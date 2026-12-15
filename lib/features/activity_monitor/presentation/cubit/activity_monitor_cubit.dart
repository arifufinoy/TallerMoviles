import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/platform/screen_service.dart';
import '../../../../core/sensors/motion_sensor_datasource.dart';
import '../../../../core/sensors/step_detector.dart';
import '../../../history/domain/entities/activity_record.dart';
import '../../../history/domain/services/calorie_estimator.dart';
import '../../data/datasources/voice_datasource.dart';
import '../../domain/entities/detection_config.dart';
import '../../domain/entities/motion_activity.dart';
import '../../domain/services/activity_classifier.dart';
import '../../domain/services/fall_detector.dart';
import '../../domain/services/stable_state_debouncer.dart';
import 'activity_monitor_state.dart';

/// Orquesta el reto:
///
///   sensors_plus ─┬─► StepDetector ─┐
///                 ├─► ActivityClassifier ─► StableStateDebouncer ─► voz
///                 └─► FallDetector ─► diálogo "¿Estás bien?" + voz
///
/// v2: además lleva la cuenta de la sesión (pasos, tiempo caminando /
/// corriendo, caídas) para poder guardarla en el historial de Supabase.
class ActivityMonitorCubit extends Cubit<ActivityMonitorState> {
  final MotionSensorDataSource sensors;
  final VoiceDataSource voice;
  final ScreenService screen;

  late final ActivityClassifier _classifier;
  late final FallDetector _fallDetector;
  late final StableStateDebouncer<MotionActivity> _debouncer;
  final StepDetector _steps = StepDetector();

  StreamSubscription<AccelSample>? _sensorSub;
  Timer? _evaluationTimer;
  DateTime? _lastEvaluation;
  DateTime? _lastRejectionLog;

  ActivityMonitorCubit({
    required this.sensors,
    required this.voice,
    required this.screen,
    DetectionConfig config = const DetectionConfig(),
  }) : super(ActivityMonitorState(config: config)) {
    _classifier = ActivityClassifier(config);
    _fallDetector = FallDetector(config);
    _debouncer = StableStateDebouncer(
      Duration(milliseconds: config.debounceMs),
    );
  }

  // ─────────────────────────── Control ───────────────────────────

  Future<void> start() async {
    if (state.isActive || state.status == MonitorStatus.starting) return;
    emit(state.copyWith(status: MonitorStatus.starting));

    // 1. Permisos en tiempo de ejecución ANTES de tocar el sensor
    final granted = await sensors.requestPermissions();
    if (isClosed) return;
    if (!granted) {
      emit(
        state.copyWith(
          status: MonitorStatus.permissionDenied,
          errorMessage: 'Se necesita el permiso de actividad física para detectar movimiento.',
        ),
      );
      return;
    }

    // 2. Voz en español
    final locale = await voice.init();
    if (isClosed) return;

    // 3. Reiniciar detectores y suscribirse al acelerómetro
    _classifier.reset();
    _fallDetector.reset();
    _debouncer.reset();
    _steps.reset();
    _lastEvaluation = null;
    await screen.keepScreenOn(true);

    _sensorSub = sensors.accelerometer.listen(
      _onSample,
      onError: (Object e) {
        if (isClosed) return;
        debugPrint('Error del acelerómetro: $e');
        emit(
          state.copyWith(
            status: MonitorStatus.error,
            errorMessage: 'Error del acelerómetro: $e',
          ),
        );
      },
    );
    _evaluationTimer = Timer.periodic(
      Duration(milliseconds: state.config.evaluationPeriodMs),
      (_) => _evaluate(),
    );

    emit(
      state.copyWith(
        status: MonitorStatus.active,
        voiceLocale: locale,
        voiceReady: locale != null,
        clearActivity: true,
        clearSession: true,
        sessionStart: DateTime.now(),
        log: _addLog('Detector iniciado'),
      ),
    );
    await voice.speak('Detector de actividad iniciado');
  }

  Future<void> stop() async {
    await _sensorSub?.cancel();
    _sensorSub = null;
    _evaluationTimer?.cancel();
    _evaluationTimer = null;
    await screen.keepScreenOn(false);
    await voice.stop();
    if (isClosed) return;
    final start = state.sessionStart;
    emit(
      state.copyWith(
        status: MonitorStatus.idle,
        clearActivity: true,
        sessionDuration: start == null
            ? null
            : DateTime.now().difference(start),
        log: _addLog('Detector detenido'),
      ),
    );
  }

  void updateConfig(DetectionConfig config) {
    _classifier.config = config;
    _fallDetector.config = config;
    _debouncer.holdTime = Duration(milliseconds: config.debounceMs);
    emit(state.copyWith(config: config));
  }

  /// Borrador del registro para el historial con los datos de la sesión.
  ActivityRecord buildDraft() {
    final walk = state.walkingTime.inSeconds;
    final run = state.runningTime.inSeconds;
    final moving = walk + run;
    final ActivityType type;
    if (moving == 0) {
      type = ActivityType.other;
    } else if (run >= moving * 0.7) {
      type = ActivityType.running;
    } else if (walk >= moving * 0.7) {
      type = ActivityType.walking;
    } else {
      type = ActivityType.mixed;
    }
    final duration = state.sessionDuration;
    return ActivityRecord(
      title: 'Sesión con detector',
      type: type,
      source: RecordSource.monitor,
      startedAt: state.sessionStart ?? DateTime.now().subtract(duration),
      duration: duration,
      steps: state.steps,
      calories: CalorieEstimator.estimate(type, duration),
      fallsDetected: state.fallsDetected,
      notes:
          'Caminando ${_minutes(state.walkingTime)} · '
          'corriendo ${_minutes(state.runningTime)}',
    );
  }

  static String _minutes(Duration d) =>
      d.inMinutes > 0 ? '${d.inMinutes} min' : '${d.inSeconds} s';

  /// Descarta la sesión terminada (ya guardada o no deseada).
  void discardSession() => emit(state.copyWith(clearSession: true));

  // ─────────────────────────── Datos ───────────────────────────

  void _onSample(AccelSample sample) {
    _classifier.addSample(sample);
    _steps.addSample(sample);
    final previousRejection = _fallDetector.lastRejection;
    final fall = _fallDetector.addSample(sample);
    if (fall != null && state.pendingFall == null) {
      _onFallDetected(fall);
    } else if (_fallDetector.lastRejection != null &&
        _fallDetector.lastRejection != previousRejection &&
        // Al correr es normal descartar golpes porque la persona sigue
        // moviéndose: solo mostramos los motivos útiles para calibrar.
        _fallDetector.lastRejectionKind != FallRejection.keptMoving) {
      _logRejection(_fallDetector.lastRejection!);
    }
  }

  /// Muestra por qué se descartó un posible impacto (máx. 1 cada 5 s para
  /// no llenar el historial mientras se corre).
  void _logRejection(String reason) {
    final now = DateTime.now();
    if (_lastRejectionLog != null &&
        now.difference(_lastRejectionLog!).inSeconds < 5) {
      return;
    }
    _lastRejectionLog = now;
    emit(state.copyWith(log: _addLog('ℹ️ $reason')));
  }

  /// Se ejecuta cada [DetectionConfig.evaluationPeriodMs] (200 ms).
  void _evaluate() {
    final now = DateTime.now();
    final elapsed = _lastEvaluation == null
        ? Duration.zero
        : now.difference(_lastEvaluation!);
    _lastEvaluation = now;

    final reading = _classifier.classify(now, steps: _steps);
    if (reading == null) return;

    // Tiempo acumulado por actividad (según el estado ya confirmado)
    var walking = state.walkingTime;
    var running = state.runningTime;
    if (state.announced == MotionActivity.walking) walking += elapsed;
    if (state.announced == MotionActivity.running) running += elapsed;

    // Mientras el diálogo de caída está abierto no se anuncian actividades.
    MotionActivity? toAnnounce;
    if (state.pendingFall == null) {
      toAnnounce = _debouncer.add(reading.activity, now);
    }
    if (toAnnounce != null) {
      voice.speak(toAnnounce.announcement);
    }

    emit(
      state.copyWith(
        reading: reading,
        candidate: _debouncer.candidate,
        candidateStableMs: _debouncer.stableFor(now).inMilliseconds,
        announced: toAnnounce,
        steps: _steps.count,
        cadence: _steps.cadence(now),
        walkingTime: walking,
        runningTime: running,
        sessionDuration: state.sessionStart == null
            ? null
            : now.difference(state.sessionStart!),
        log: toAnnounce != null
            ? _addLog(
                '🔊 "${toAnnounce.announcement}" '
                '(std ${reading.std.toStringAsFixed(2)} m/s², '
                '${reading.recentSteps ?? 0} pasos/2 s)',
              )
            : null,
      ),
    );
  }

  // ─────────────────────────── Caídas ───────────────────────────

  void _onFallDetected(FallEvent fall, {bool simulated = false}) {
    voice.speak('Se detectó una posible caída. ¿Estás bien?');
    emit(
      state.copyWith(
        pendingFall: fall,
        // La prueba del diálogo no cuenta como caída real en la sesión
        fallsDetected: state.fallsDetected + (simulated ? 0 : 1),
        log: _addLog(
          '${simulated ? '🧪 Prueba de caída' : '⚠️ Caída'}: pico ${fall.peakG.toStringAsFixed(1)} g, '
          'giro ${fall.orientationChangeDeg.toStringAsFixed(0)}°'
          '${fall.hadFreeFall ? ', con caída libre' : ''}',
        ),
      ),
    );
  }

  /// El diálogo lleva 15 s sin respuesta.
  void fallNoResponse() {
    voice.speak(
      'No hemos recibido respuesta. Por favor, confirma si estás bien.',
    );
    emit(state.copyWith(log: _addLog('Sin respuesta tras 15 s')));
  }

  /// El usuario respondió al diálogo.
  void resolveFall({required bool isOk}) {
    voice.speak(
      isOk
          ? 'Perfecto, seguimos con tu actividad'
          : 'Mantén la calma. Pide ayuda a alguien cercano.',
    );
    _debouncer.reset();
    emit(
      state.copyWith(
        clearPendingFall: true,
        log: _addLog(
          isOk ? 'Usuario: "Estoy bien"' : 'Usuario: "Necesito ayuda"',
        ),
      ),
    );
  }

  /// Permite probar el diálogo sin caerse (botón en calibración).
  void simulateFall() {
    final now = DateTime.now();
    _onFallDetected(
      FallEvent(
        impactTime: now,
        detectedAt: now,
        peakMagnitude: state.config.impactThreshold,
        orientationChangeDeg: 90,
        postImpactStd: 0,
      ),
      simulated: true,
    );
  }

  List<MonitorLogEntry> _addLog(String message) {
    final list = [MonitorLogEntry(DateTime.now(), message), ...state.log];
    return list.length > 30 ? list.sublist(0, 30) : list;
  }

  @override
  Future<void> close() async {
    await _sensorSub?.cancel();
    _evaluationTimer?.cancel();
    await screen.keepScreenOn(false);
    await voice.stop();
    return super.close();
  }
}
