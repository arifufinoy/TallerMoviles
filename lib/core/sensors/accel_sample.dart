import 'dart:math' as math;

/// Muestra cruda del acelerómetro (m/s², incluye la gravedad).
class AccelSample {
  final DateTime time;
  final double x;
  final double y;
  final double z;

  /// Magnitud resultante |a| = √(x² + y² + z²). No depende de cómo esté
  /// orientado el teléfono en el bolsillo; en reposo vale ≈ 9.81 m/s².
  final double magnitude;

  AccelSample(this.time, this.x, this.y, this.z)
    : magnitude = math.sqrt(x * x + y * y + z * z);
}
