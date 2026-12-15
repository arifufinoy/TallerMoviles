import 'package:equatable/equatable.dart';

import '../../domain/entities/detection_config.dart';
import '../../domain/entities/motion_activity.dart';
import '../../domain/services/fall_detector.dart';

enum MonitorStatus { idle, starting, active, permissionDenied, error }

/// Entrada del historial en pantalla (útil en la demo para ver cuánto tardó
/// cada aviso y por qué se descartó una caída).
class MonitorLogEntry extends Equatable {
  final DateTime time;
  final String message;

  const MonitorLogEntry(this.time, this.message);

  @override
  List<Object?> get props => [time, message];
}

class ActivityMonitorState extends Equatable {
  final MonitorStatus status;
  final DetectionConfig config;

  /// Última clasificación "cruda" (antes del debounce).
  final ActivityReading? reading;

  /// Estado que el debounce considera candidato y cuánto lleva estable.
  final MotionActivity? candidate;
  final int candidateStableMs;

  /// Último estado anunciado por voz.
  final MotionActivity? announced;

  /// Caída pendiente de confirmación (muestra el diálogo).
  final FallEvent? pendingFall;

  /// Locale de voz en uso, o null si no hay voz en español.
  final String? voiceLocale;
  final bool voiceReady;

  final String? errorMessage;
  final List<MonitorLogEntry> log;

  // ─── Sesión (para guardarla en el historial) ───
  final DateTime? sessionStart;
  final Duration sessionDuration;
  final int steps;
  final double cadence; // pasos/min
  final Duration walkingTime;
  final Duration runningTime;
  final int fallsDetected;

  const ActivityMonitorState({
    this.status = MonitorStatus.idle,
    this.config = const DetectionConfig(),
    this.reading,
    this.candidate,
    this.candidateStableMs = 0,
    this.announced,
    this.pendingFall,
    this.voiceLocale,
    this.voiceReady = false,
    this.errorMessage,
    this.log = const [],
    this.sessionStart,
    this.sessionDuration = Duration.zero,
    this.steps = 0,
    this.cadence = 0,
    this.walkingTime = Duration.zero,
    this.runningTime = Duration.zero,
    this.fallsDetected = 0,
  });

  bool get isActive => status == MonitorStatus.active;

  /// Hay una sesión terminada con datos para guardar.
  bool get canSave =>
      !isActive && sessionStart != null && sessionDuration.inSeconds >= 5;

  ActivityMonitorState copyWith({
    MonitorStatus? status,
    DetectionConfig? config,
    ActivityReading? reading,
    MotionActivity? candidate,
    int? candidateStableMs,
    MotionActivity? announced,
    FallEvent? pendingFall,
    bool clearPendingFall = false,
    bool clearActivity = false,
    String? voiceLocale,
    bool? voiceReady,
    String? errorMessage,
    List<MonitorLogEntry>? log,
    DateTime? sessionStart,
    bool clearSession = false,
    Duration? sessionDuration,
    int? steps,
    double? cadence,
    Duration? walkingTime,
    Duration? runningTime,
    int? fallsDetected,
  }) {
    return ActivityMonitorState(
      status: status ?? this.status,
      config: config ?? this.config,
      reading: clearActivity ? null : (reading ?? this.reading),
      candidate: clearActivity ? null : (candidate ?? this.candidate),
      candidateStableMs: clearActivity
          ? 0
          : (candidateStableMs ?? this.candidateStableMs),
      announced: clearActivity ? null : (announced ?? this.announced),
      pendingFall: clearPendingFall ? null : (pendingFall ?? this.pendingFall),
      voiceLocale: voiceLocale ?? this.voiceLocale,
      voiceReady: voiceReady ?? this.voiceReady,
      errorMessage: errorMessage,
      log: log ?? this.log,
      sessionStart: sessionStart ?? (clearSession ? null : this.sessionStart),
      sessionDuration: clearSession
          ? Duration.zero
          : (sessionDuration ?? this.sessionDuration),
      steps: clearSession ? 0 : (steps ?? this.steps),
      cadence: clearSession ? 0 : (cadence ?? this.cadence),
      walkingTime: clearSession
          ? Duration.zero
          : (walkingTime ?? this.walkingTime),
      runningTime: clearSession
          ? Duration.zero
          : (runningTime ?? this.runningTime),
      fallsDetected: clearSession ? 0 : (fallsDetected ?? this.fallsDetected),
    );
  }

  @override
  List<Object?> get props => [
    status,
    config,
    reading,
    candidate,
    candidateStableMs,
    announced,
    pendingFall,
    voiceLocale,
    voiceReady,
    errorMessage,
    log,
    sessionStart,
    sessionDuration,
    steps,
    cadence,
    walkingTime,
    runningTime,
    fallsDetected,
  ];
}
