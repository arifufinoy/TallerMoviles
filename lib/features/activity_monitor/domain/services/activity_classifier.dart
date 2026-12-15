import 'dart:collection';
import 'dart:math' as math;

import '../../../../core/sensors/step_detector.dart';
import '../entities/detection_config.dart';
import '../entities/motion_activity.dart';

/// Clasifica la actividad a partir de datos crudos del acelerómetro.
///
/// Idea: la magnitud |a| = √(x²+y²+z²) vale ≈9.8 m/s² en reposo sin importar
/// la orientación. Al caminar oscila suavemente con cada paso y al correr
/// oscila mucho más fuerte. La **desviación estándar** de la magnitud en una
/// ventana deslizante mide esa intensidad:
///
///   std < stationaryStdMax  o  < 3 pasos en 2 s   → quieto
///   std ≥ runningStdMin     o  ≥ 7 pasos en 3 s   → corriendo
///   en otro caso                                   → caminando
///
/// Usar la ventana completa (y no muestra por muestra) es el primer filtro
/// contra el ruido: un pico aislado apenas cambia la desviación estándar.
class ActivityClassifier {
  DetectionConfig config;

  final Queue<AccelSample> _window = Queue<AccelSample>();

  ActivityClassifier(this.config);

  void addSample(AccelSample sample) {
    _window.addLast(sample);
    _trim(sample.time);
  }

  void _trim(DateTime now) {
    final limit = now.subtract(Duration(milliseconds: config.windowMs));
    while (_window.isNotEmpty && _window.first.time.isBefore(limit)) {
      _window.removeFirst();
    }
  }

  void reset() => _window.clear();

  /// Devuelve `null` si aún no hay suficientes muestras (primer segundo).
  ///
  /// [steps]: si se pasa el detector de pasos, la clasificación usa también
  /// la cadencia (v2):
  ///  - caminar/correr exige ≥ 3 pasos en los últimos 2 s (evita anunciar
  ///    "caminando" al mover el teléfono en la mano);
  ///  - ≥ 7 pasos en 3 s (≈ 140 pasos/min) también cuenta como correr.
  ActivityReading? classify(DateTime now, {StepDetector? steps}) {
    _trim(now);
    // A ~50 Hz una ventana de 1.5 s tiene ~75 muestras; exigimos al menos
    // un tercio para no clasificar con datos incompletos.
    final minSamples = (config.windowMs / 20 / 3).round();
    if (_window.length < minSamples) return null;

    double sum = 0;
    for (final s in _window) {
      sum += s.magnitude;
    }
    final mean = sum / _window.length;

    double sq = 0;
    for (final s in _window) {
      final d = s.magnitude - mean;
      sq += d * d;
    }
    final std = math.sqrt(sq / _window.length);

    final recentSteps = steps?.stepsInLast(
      Duration(milliseconds: config.cadenceWindowMs),
      now,
    );
    final runningSteps = steps?.stepsInLast(
      Duration(milliseconds: config.runningCadenceWindowMs),
      now,
    );
    final noSteps =
        recentSteps != null && recentSteps < config.minStepsForMovement;
    final runningCadence =
        runningSteps != null && runningSteps >= config.runningMinSteps;

    final MotionActivity activity;
    if (std < config.stationaryStdMax || noSteps) {
      activity = MotionActivity.stationary;
    } else if (std >= config.runningStdMin || runningCadence) {
      activity = MotionActivity.running;
    } else {
      activity = MotionActivity.walking;
    }

    return ActivityReading(
      activity: activity,
      std: std,
      meanMagnitude: mean,
      sampleCount: _window.length,
      recentSteps: recentSteps,
    );
  }
}
