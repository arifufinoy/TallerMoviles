import 'dart:math' as math;

import 'package:equatable/equatable.dart';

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

/// Muestra cruda del acelerómetro (m/s², incluye la gravedad).
class AccelSample {
  final DateTime time;
  final double x;
  final double y;
  final double z;
  final double magnitude;

  /// Magnitud resultante de los tres ejes: |a| = √(x² + y² + z²).
  /// Es independiente de cómo esté orientado el teléfono en el bolsillo.
  AccelSample(this.time, this.x, this.y, this.z)
      : magnitude = math.sqrt(x * x + y * y + z * z);
}

/// Resultado de clasificar una ventana de datos.
class ActivityReading extends Equatable {
  final MotionActivity activity;

  /// Desviación estándar de la magnitud en la ventana (m/s²).
  final double std;

  /// Magnitud media en la ventana (≈9.8 m/s² en reposo).
  final double meanMagnitude;

  final int sampleCount;

  const ActivityReading({
    required this.activity,
    required this.std,
    required this.meanMagnitude,
    required this.sampleCount,
  });

  @override
  List<Object?> get props => [activity, std, meanMagnitude, sampleCount];
}
