import 'dart:collection';
import 'dart:math' as math;

import '../entities/detection_config.dart';
import '../entities/motion_activity.dart';

/// Datos de una caída detectada.
class FallEvent {
  final DateTime impactTime;
  final DateTime detectedAt;

  /// Pico de magnitud en el impacto (m/s²).
  final double peakMagnitude;

  /// Cambio de orientación entre antes y después del impacto (grados).
  final double orientationChangeDeg;

  /// Desviación estándar después del impacto (m/s²).
  final double postImpactStd;

  const FallEvent({
    required this.impactTime,
    required this.detectedAt,
    required this.peakMagnitude,
    required this.orientationChangeDeg,
    required this.postImpactStd,
  });

  double get peakG => peakMagnitude / DetectionConfig.g;
}

/// Detector de caídas sobre datos crudos del acelerómetro (sensors_plus).
///
/// Una caída produce tres señales casi simultáneas:
///  1. **Impacto**: un pico brusco de |a| muy por encima de 1 g.
///  2. **Cambio de postura**: el vector de gravedad (la media de x, y, z)
///     apunta a otro lado antes y después (de pie → tumbado).
///  3. **Reposo posterior**: tras el golpe la persona queda en el suelo.
///
/// Para reducir falsos positivos se exigen las TRES:
///  - Un pico de ruido aislado o un bache al correr cumplen (1), pero el
///    usuario sigue moviéndose (falla 3) y la orientación no cambia (falla 2).
///  - Un salto termina con impacto y reposo, pero de pie (falla 2).
///  - Después de una detección hay un tiempo de espera (cooldown) para no
///    lanzar varios diálogos por la misma caída.
///
/// La confirmación ocurre ~1.4 s después del impacto, que en la práctica es
/// "inmediato" para el usuario.
class FallDetector {
  DetectionConfig config;

  /// Guardamos ~3.5 s de historia: 1.5 s previos + 1.4 s posteriores + margen.
  static const _historyMs = 3500;
  final Queue<AccelSample> _history = Queue<AccelSample>();

  AccelSample? _pendingImpact;
  DateTime? _cooldownUntil;

  FallDetector(this.config);

  bool get isEvaluating => _pendingImpact != null;

  void reset() {
    _history.clear();
    _pendingImpact = null;
    _cooldownUntil = null;
  }

  /// Procesa una muestra. Devuelve un [FallEvent] cuando se confirma una caída.
  FallEvent? addSample(AccelSample s) {
    _history.addLast(s);
    final limit = s.time.subtract(const Duration(milliseconds: _historyMs));
    while (_history.isNotEmpty && _history.first.time.isBefore(limit)) {
      _history.removeFirst();
    }

    final inCooldown =
        _cooldownUntil != null && s.time.isBefore(_cooldownUntil!);

    // FASE 1: buscar impacto
    if (_pendingImpact == null) {
      if (!inCooldown && s.magnitude >= config.impactThreshold) {
        _pendingImpact = s;
      }
      return null;
    }

    // Si durante los primeros instantes llega un pico mayor, ese es el impacto
    final impact = _pendingImpact!;
    final sinceImpact = s.time.difference(impact.time).inMilliseconds;
    if (sinceImpact < config.postImpactStartMs &&
        s.magnitude > impact.magnitude) {
      _pendingImpact = s;
      return null;
    }

    // FASE 2: esperar a tener la ventana posterior completa
    if (sinceImpact < config.postImpactEndMs) return null;

    _pendingImpact = null;
    final event = _evaluate(impact, s.time);
    if (event != null) {
      _cooldownUntil =
          s.time.add(Duration(milliseconds: config.fallCooldownMs));
    }
    return event;
  }

  FallEvent? _evaluate(AccelSample impact, DateTime now) {
    final t0 = impact.time;
    final pre = _between(
      t0.subtract(Duration(milliseconds: config.preImpactStartMs)),
      t0.subtract(Duration(milliseconds: config.preImpactEndMs)),
    );
    final post = _between(
      t0.add(Duration(milliseconds: config.postImpactStartMs)),
      t0.add(Duration(milliseconds: config.postImpactEndMs)),
    );
    if (pre.length < 5 || post.length < 5) return null;

    // Reposo posterior
    final postStd = _std(post);
    if (postStd > config.postImpactStdMax) return null;

    // Cambio de orientación (ángulo entre vectores de gravedad medios)
    final angle = _angleDeg(_meanVector(pre), _meanVector(post));
    if (angle < config.orientationChangeDeg) return null;

    return FallEvent(
      impactTime: t0,
      detectedAt: now,
      peakMagnitude: impact.magnitude,
      orientationChangeDeg: angle,
      postImpactStd: postStd,
    );
  }

  List<AccelSample> _between(DateTime from, DateTime to) => _history
      .where((s) => !s.time.isBefore(from) && !s.time.isAfter(to))
      .toList();

  static double _std(List<AccelSample> samples) {
    final mean =
        samples.fold<double>(0, (a, s) => a + s.magnitude) / samples.length;
    final variance = samples.fold<double>(
            0, (a, s) => a + (s.magnitude - mean) * (s.magnitude - mean)) /
        samples.length;
    return math.sqrt(variance);
  }

  static List<double> _meanVector(List<AccelSample> samples) {
    double x = 0, y = 0, z = 0;
    for (final s in samples) {
      x += s.x;
      y += s.y;
      z += s.z;
    }
    final n = samples.length;
    return [x / n, y / n, z / n];
  }

  static double _angleDeg(List<double> a, List<double> b) {
    final dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    final na = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
    final nb = math.sqrt(b[0] * b[0] + b[1] * b[1] + b[2] * b[2]);
    if (na == 0 || nb == 0) return 0;
    final cos = (dot / (na * nb)).clamp(-1.0, 1.0);
    return math.acos(cos) * 180 / math.pi;
  }
}
