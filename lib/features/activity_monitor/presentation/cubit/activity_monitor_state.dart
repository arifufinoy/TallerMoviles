import 'package:equatable/equatable.dart';

import '../../domain/entities/detection_config.dart';
import '../../domain/entities/motion_activity.dart';
import '../../domain/services/fall_detector.dart';

enum MonitorStatus { idle, starting, active, permissionDenied, error }

/// Entrada del historial que se muestra en pantalla (útil en la demo para
/// ver cuánto tardó cada aviso).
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
  });

  bool get isActive => status == MonitorStatus.active;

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
  }) {
    return ActivityMonitorState(
      status: status ?? this.status,
      config: config ?? this.config,
      reading: clearActivity ? null : (reading ?? this.reading),
      candidate: clearActivity ? null : (candidate ?? this.candidate),
      candidateStableMs:
          clearActivity ? 0 : (candidateStableMs ?? this.candidateStableMs),
      announced: clearActivity ? null : (announced ?? this.announced),
      pendingFall: clearPendingFall ? null : (pendingFall ?? this.pendingFall),
      voiceLocale: voiceLocale ?? this.voiceLocale,
      voiceReady: voiceReady ?? this.voiceReady,
      errorMessage: errorMessage,
      log: log ?? this.log,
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
      ];
}
