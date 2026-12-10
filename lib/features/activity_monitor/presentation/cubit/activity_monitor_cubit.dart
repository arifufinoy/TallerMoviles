import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/platform/screen_service.dart';
import '../../data/datasources/motion_sensor_datasource.dart';
import '../../data/datasources/voice_datasource.dart';
import '../../domain/entities/detection_config.dart';
import '../../domain/entities/motion_activity.dart';
import '../../domain/services/activity_classifier.dart';
import '../../domain/services/fall_detector.dart';
import '../../domain/services/stable_state_debouncer.dart';
import 'activity_monitor_state.dart';

/// Orquesta el reto:
///
///   sensors_plus ──► ActivityClassifier ──► StableStateDebouncer ──► voz
///        │
///        └────────► FallDetector ──► diálogo "¿Estás bien?" + voz
class ActivityMonitorCubit extends Cubit<ActivityMonitorState> {
  final MotionSensorDataSource sensors;
  final VoiceDataSource voice;
  final ScreenService screen;

  late final ActivityClassifier _classifier;
  late final FallDetector _fallDetector;
  late final StableStateDebouncer<MotionActivity> _debouncer;

  StreamSubscription<AccelSample>? _sensorSub;
  Timer? _evaluationTimer;

  ActivityMonitorCubit({
    required this.sensors,
    required this.voice,
    required this.screen,
    DetectionConfig config = const DetectionConfig(),
  }) : super(ActivityMonitorState(config: config)) {
    _classifier = ActivityClassifier(config);
    _fallDetector = FallDetector(config);
    _debouncer =
        StableStateDebouncer(Duration(milliseconds: config.debounceMs));
  }

  // ─────────────────────────── Control ───────────────────────────

  Future<void> start() async {
    if (state.isActive || state.status == MonitorStatus.starting) return;
    emit(state.copyWith(status: MonitorStatus.starting));

    // 1. Permisos en tiempo de ejecución ANTES de tocar el sensor
    final granted = await sensors.requestPermissions();
    if (isClosed) return;
    if (!granted) {
      emit(state.copyWith(
        status: MonitorStatus.permissionDenied,
        errorMessage:
            'Se necesita el permiso de actividad física para detectar movimiento.',
      ));
      return;
    }

    // 2. Voz en español
    final locale = await voice.init();
    if (isClosed) return;

    // 3. Reiniciar detectores y suscribirse al acelerómetro
    _classifier.reset();
    _fallDetector.reset();
    _debouncer.reset();
    await screen.keepScreenOn(true);

    _sensorSub = sensors.accelerometer.listen(
      _onSample,
      onError: (Object e) {
        if (isClosed) return;
        debugPrint('Error del acelerómetro: $e');
        emit(state.copyWith(
          status: MonitorStatus.error,
          errorMessage: 'Error del acelerómetro: $e',
        ));
      },
    );
    _evaluationTimer = Timer.periodic(
      Duration(milliseconds: state.config.evaluationPeriodMs),
      (_) => _evaluate(),
    );

    emit(state.copyWith(
      status: MonitorStatus.active,
      voiceLocale: locale,
      voiceReady: locale != null,
      clearActivity: true,
      log: _addLog('Detector iniciado'),
    ));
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
    emit(state.copyWith(
      status: MonitorStatus.idle,
      clearActivity: true,
      log: _addLog('Detector detenido'),
    ));
  }

  void updateConfig(DetectionConfig config) {
    _classifier.config = config;
    _fallDetector.config = config;
    _debouncer.holdTime = Duration(milliseconds: config.debounceMs);
    emit(state.copyWith(config: config));
  }

  // ─────────────────────────── Datos ───────────────────────────

  void _onSample(AccelSample sample) {
    _classifier.addSample(sample);
    final fall = _fallDetector.addSample(sample);
    if (fall != null && state.pendingFall == null) {
      _onFallDetected(fall);
    }
  }

  /// Se ejecuta cada [DetectionConfig.evaluationPeriodMs] (200 ms).
  void _evaluate() {
    final now = DateTime.now();
    final reading = _classifier.classify(now);
    if (reading == null) return;

    // Mientras el diálogo de caída está abierto no se anuncian actividades
    // (no queremos hablar encima de la alerta).
    MotionActivity? toAnnounce;
    if (state.pendingFall == null) {
      toAnnounce = _debouncer.add(reading.activity, now);
    }

    if (toAnnounce != null) {
      voice.speak(toAnnounce.announcement);
    }

    emit(state.copyWith(
      reading: reading,
      candidate: _debouncer.candidate,
      candidateStableMs: _debouncer.stableFor(now).inMilliseconds,
      announced: toAnnounce,
      log: toAnnounce != null
          ? _addLog('🔊 "${toAnnounce.announcement}" '
              '(std ${reading.std.toStringAsFixed(2)} m/s²)')
          : null,
    ));
  }

  // ─────────────────────────── Caídas ───────────────────────────

  void _onFallDetected(FallEvent fall) {
    voice.speak('Se detectó una posible caída. ¿Estás bien?');
    emit(state.copyWith(
      pendingFall: fall,
      log: _addLog('⚠️ Caída: pico ${fall.peakG.toStringAsFixed(1)} g, '
          'giro ${fall.orientationChangeDeg.toStringAsFixed(0)}°'),
    ));
  }

  /// El diálogo lleva 15 s sin respuesta.
  void fallNoResponse() {
    voice.speak(
        'No hemos recibido respuesta. Por favor, confirma si estás bien.');
    emit(state.copyWith(log: _addLog('Sin respuesta tras 15 s')));
  }

  /// El usuario respondió al diálogo.
  void resolveFall({required bool isOk}) {
    voice.speak(isOk
        ? 'Perfecto, seguimos con tu actividad'
        : 'Mantén la calma. Pide ayuda a alguien cercano.');
    // Tras la caída la actividad pudo cambiar: volvemos a confirmar el
    // estado actual desde cero para anunciarlo de nuevo.
    _debouncer.reset();
    emit(state.copyWith(
      clearPendingFall: true,
      log: _addLog(isOk ? 'Usuario: "Estoy bien"' : 'Usuario: "Necesito ayuda"'),
    ));
  }

  /// Permite probar el diálogo sin caerse (botón en calibración).
  void simulateFall() {
    final now = DateTime.now();
    _onFallDetected(FallEvent(
      impactTime: now,
      detectedAt: now,
      peakMagnitude: state.config.impactThreshold,
      orientationChangeDeg: 90,
      postImpactStd: 0,
    ));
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
