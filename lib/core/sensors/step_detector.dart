import 'dart:collection';

import 'accel_sample.dart';

/// Parámetros del detector de pasos.
class StepDetectorConfig {
  /// Filtro pasa-bajos (media móvil exponencial) sobre |a|.
  /// 0.4 a 50 Hz ≈ corte de 5 Hz: deja pasar el ritmo de los pasos
  /// (1.5–3 Hz) y elimina el ruido y las vibraciones del sensor.
  final double smoothingAlpha;

  /// Línea base lenta (≈ gravedad, constante de tiempo ~1 s).
  final double baselineAlpha;

  /// Cuánto debe superar la señal filtrada a la línea base para contar
  /// un paso (m/s²).
  final double riseThreshold;

  /// La señal debe volver por debajo de este nivel (por debajo de la
  /// línea base) antes de poder contar el siguiente paso (histéresis).
  final double resetThreshold;

  /// Tiempo mínimo entre dos pasos. 300 ms = 200 pasos/min, más rápido que
  /// cualquier carrera normal (150–180 pasos/min).
  final int minStepIntervalMs;

  const StepDetectorConfig({
    this.smoothingAlpha = 0.4,
    this.baselineAlpha = 0.02,
    this.riseThreshold = 0.8,
    this.resetThreshold = -0.2,
    this.minStepIntervalMs = 300,
  });
}

/// Detector de pasos sobre datos crudos de sensors_plus.
///
/// La versión del taller contaba un paso cada vez que la magnitud cruzaba
/// 12 m/s². En la práctica cada pisada genera VARIOS cruces (golpe del
/// talón, impulso de la punta y vibración), por eso 20 pasos reales se
/// contaban como 40–50. Este detector lo corrige con tres filtros:
///
///  1. **Pasa-bajos**: suaviza la señal y funde los sub-picos de una pisada
///     en uno solo.
///  2. **Umbral dinámico con histéresis**: compara contra una línea base
///     que sigue a la gravedad (no un 12 fijo) y exige que la señal baje
///     antes de contar otro paso.
///  3. **Periodo refractario** de 300 ms entre pasos.
class StepDetector {
  final StepDetectorConfig config;

  double? _smoothed;
  double? _baseline;
  bool _armed = true;
  DateTime? _lastStep;
  int _count = 0;
  final Queue<DateTime> _recent = Queue<DateTime>();

  StepDetector([this.config = const StepDetectorConfig()]);

  int get count => _count;
  DateTime? get lastStep => _lastStep;

  void reset() {
    _smoothed = null;
    _baseline = null;
    _armed = true;
    _lastStep = null;
    _count = 0;
    _recent.clear();
  }

  /// Procesa una muestra. Devuelve `true` si se detectó un paso.
  bool addSample(AccelSample s) {
    final m = s.magnitude;
    if (_smoothed == null) {
      _smoothed = m;
      _baseline = m;
      return false;
    }
    _smoothed = _smoothed! + config.smoothingAlpha * (m - _smoothed!);
    _baseline = _baseline! + config.baselineAlpha * (m - _baseline!);
    final delta = _smoothed! - _baseline!;

    if (!_armed) {
      if (delta < config.resetThreshold) _armed = true;
      return false;
    }

    if (delta > config.riseThreshold) {
      final last = _lastStep;
      if (last == null ||
          s.time.difference(last).inMilliseconds >= config.minStepIntervalMs) {
        _armed = false;
        _lastStep = s.time;
        _count++;
        _recent.addLast(s.time);
        while (_recent.length > 64) {
          _recent.removeFirst();
        }
        return true;
      }
    }
    return false;
  }

  /// Pasos detectados en los últimos [window].
  int stepsInLast(Duration window, DateTime now) {
    final from = now.subtract(window);
    return _recent.where((t) => t.isAfter(from)).length;
  }

  /// Cadencia en pasos por minuto, medida en los últimos [window].
  double cadence(DateTime now, {Duration window = const Duration(seconds: 6)}) {
    final n = stepsInLast(window, now);
    return n * 60000 / window.inMilliseconds;
  }
}
