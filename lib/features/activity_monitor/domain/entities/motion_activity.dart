import 'package:equatable/equatable.dart';

export '../../../../core/sensors/accel_sample.dart';

/// Estados de actividad que la app detecta y anuncia por voz.
enum MotionActivity {
  stationary,
  walking,
  running;

  /// Texto corto para la interfaz.
  String get label {
    switch (this) {
      case MotionActivity.stationary:
        return 'Quieto';
      case MotionActivity.walking:
        return 'Caminando';
      case MotionActivity.running:
        return 'Corriendo';
    }
  }

  /// Frase que se dice en voz alta cuando el estado cambia.
  String get announcement {
    switch (this) {
      case MotionActivity.stationary:
        return 'Te has detenido';
      case MotionActivity.walking:
        return 'Estás caminando';
      case MotionActivity.running:
        return 'Estás corriendo';
    }
  }
}

/// Resultado de clasificar una ventana de datos.
class ActivityReading extends Equatable {
  final MotionActivity activity;

  /// Desviación estándar de la magnitud en la ventana (m/s²).
  final double std;

  /// Magnitud media en la ventana (≈9.8 m/s² en reposo).
  final double meanMagnitude;

  final int sampleCount;

  /// Pasos detectados en la ventana de cadencia (null si no se usó).
  final int? recentSteps;

  const ActivityReading({
    required this.activity,
    required this.std,
    required this.meanMagnitude,
    required this.sampleCount,
    this.recentSteps,
  });

  @override
  List<Object?> get props => [
    activity,
    std,
    meanMagnitude,
    sampleCount,
    recentSteps,
  ];
}
