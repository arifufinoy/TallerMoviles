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

  /// true si antes del impacto hubo una fase de caída libre.
  final bool hadFreeFall;

  const FallEvent({
    required this.impactTime,
    required this.detectedAt,
    required this.peakMagnitude,
    required this.orientationChangeDeg,
    required this.postImpactStd,
    this.hadFreeFall = false,
  });

  double get peakG => peakMagnitude / DetectionConfig.g;
}

/// Por qué se descartó un posible impacto.
enum FallRejection { insufficientData, keptMoving, noOrientationChange }

/// Detector de caídas sobre datos crudos del acelerómetro (sensors_plus).
///
/// Una caída produce casi a la vez:
///  1. **Impacto**: pico de |a| (≥ 1.8 g), o uno más suave (≥ 1.4 g) si
///     antes hubo **caída libre** (|a| < 0.5 g durante ≥ 80 ms).
///  2. **Cambio de postura**: el vector de gravedad apunta a otro lado
///     antes y después (de pie → tumbado), ≥ 35°.
///  3. **Reposo posterior**: tras el golpe la persona queda en el suelo.
///
/// Se exigen 1 + 2 + 3 para evitar falsos positivos (un golpe al correr no
/// cambia la orientación y no termina en reposo; un salto termina de pie).
/// Cada candidato descartado deja el motivo en [lastRejection], que la app
/// muestra en el historial para poder calibrar.
class FallDetector {
  DetectionConfig config;

  /// ~3.5 s de historia: 1.5 s previos + 1.5 s posteriores + margen.
  static const _historyMs = 3500;
  final Queue<AccelSample> _history = Queue<AccelSample>();

  AccelSample? _pendingImpact;
  bool _pendingHadFreeFall = false;
  DateTime? _cooldownUntil;

  DateTime? _freeFallStart;
  DateTime? _lastFreeFallEnd;

  /// Motivo del último candidato descartado (para diagnóstico).
  String? lastRejection;
  FallRejection? lastRejectionKind;

  FallDetector(this.config);

  bool get isEvaluating => _pendingImpact != null;

  void reset() {
    _history.clear();
    _pendingImpact = null;
    _pendingHadFreeFall = false;
    _cooldownUntil = null;
    _freeFallStart = null;
    _lastFreeFallEnd = null;
    lastRejection = null;
    lastRejectionKind = null;
  }

  /// Procesa una muestra. Devuelve un [FallEvent] cuando se confirma.
  /// Si un candidato se descarta, [lastRejection] cambia y se devuelve null.
  FallEvent? addSample(AccelSample s) {
    _history.addLast(s);
    final limit = s.time.subtract(const Duration(milliseconds: _historyMs));
    while (_history.isNotEmpty && _history.first.time.isBefore(limit)) {
      _history.removeFirst();
    }

    _trackFreeFall(s);

    final inCooldown =
        _cooldownUntil != null && s.time.isBefore(_cooldownUntil!);

    // FASE 1: buscar impacto
    if (_pendingImpact == null) {
      if (inCooldown) return null;
      final freeFallRecent =
          _lastFreeFallEnd != null &&
          s.time.difference(_lastFreeFallEnd!).inMilliseconds <= 700;
      final threshold = freeFallRecent
          ? config.softImpactThreshold
          : config.impactThreshold;
      if (s.magnitude >= threshold) {
        _pendingImpact = s;
        _pendingHadFreeFall = freeFallRecent;
      }
      return null;
    }

    // En los primeros instantes, si llega un pico mayor, ese es el impacto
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
    final event = _evaluate(impact, s.time, _pendingHadFreeFall);
    if (event != null) {
      _cooldownUntil = s.time.add(
        Duration(milliseconds: config.fallCooldownMs),
      );
      _lastFreeFallEnd = null;
    }
    return event;
  }

  void _trackFreeFall(AccelSample s) {
    if (s.magnitude < config.freeFallThreshold) {
      _freeFallStart ??= s.time;
    } else if (_freeFallStart != null) {
      final dur = s.time.difference(_freeFallStart!).inMilliseconds;
      if (dur >= config.freeFallMinMs) _lastFreeFallEnd = s.time;
      _freeFallStart = null;
    }
  }

  FallEvent? _evaluate(AccelSample impact, DateTime now, bool hadFreeFall) {
    final t0 = impact.time;
    final peakG = (impact.magnitude / DetectionConfig.g).toStringAsFixed(1);
    final pre = _between(
      t0.subtract(Duration(milliseconds: config.preImpactStartMs)),
      t0.subtract(Duration(milliseconds: config.preImpactEndMs)),
    );
    final post = _between(
      t0.add(Duration(milliseconds: config.postImpactStartMs)),
      t0.add(Duration(milliseconds: config.postImpactEndMs)),
    );
    if (pre.length < 5 || post.length < 5) {
      lastRejection = 'Impacto $peakG g descartado: faltan datos';
      lastRejectionKind = FallRejection.insufficientData;
      return null;
    }

    final postStd = _std(post);
    if (postStd > config.postImpactStdMax) {
      lastRejection =
          'Impacto $peakG g descartado: siguió moviéndose '
          '(${postStd.toStringAsFixed(1)} > '
          '${config.postImpactStdMax.toStringAsFixed(1)} m/s²)';
      lastRejectionKind = FallRejection.keptMoving;
      return null;
    }

    final angle = _angleDeg(_meanVector(pre), _meanVector(post));
    if (angle < config.orientationChangeDeg) {
      lastRejection =
          'Impacto $peakG g descartado: giro '
          '${angle.toStringAsFixed(0)}° '
          '(< ${config.orientationChangeDeg.toStringAsFixed(0)}°)';
      lastRejectionKind = FallRejection.noOrientationChange;
      return null;
    }

    lastRejection = null;
    lastRejectionKind = null;
    return FallEvent(
      impactTime: t0,
      detectedAt: now,
      peakMagnitude: impact.magnitude,
      orientationChangeDeg: angle,
      postImpactStd: postStd,
      hadFreeFall: hadFreeFall,
    );
  }

  List<AccelSample> _between(DateTime from, DateTime to) => _history
      .where((s) => !s.time.isBefore(from) && !s.time.isAfter(to))
      .toList();

  static double _std(List<AccelSample> samples) {
    final mean =
        samples.fold<double>(0, (a, s) => a + s.magnitude) / samples.length;
    final variance =
        samples.fold<double>(
          0,
          (a, s) => a + (s.magnitude - mean) * (s.magnitude - mean),
        ) /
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
