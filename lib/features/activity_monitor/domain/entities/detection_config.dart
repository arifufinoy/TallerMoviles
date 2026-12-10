import 'package:equatable/equatable.dart';

/// Parámetros de detección del reto.
///
/// Todos los valores están en m/s² (1 g = 9.81 m/s²), milisegundos o grados.
/// Las justificaciones completas están en el README del proyecto.
/// Como la sensibilidad cambia entre teléfonos, los umbrales principales se
/// pueden ajustar en la app (botón de calibración) sin recompilar.
class DetectionConfig extends Equatable {
  /// Gravedad estándar.
  static const double g = 9.81;

  // ─────────────── Clasificación de actividad ───────────────

  /// Ventana deslizante sobre la que se calcula la desviación estándar de la
  /// magnitud. 1.5 s contiene ~3 pasos caminando (≈2 pasos/s) y ~4-5
  /// corriendo, suficiente para que la medida sea estable, y lo bastante
  /// corta para reaccionar rápido.
  final int windowMs;

  /// Cada cuánto se clasifica la ventana (5 veces por segundo).
  final int evaluationPeriodMs;

  /// Por debajo de esta desviación estándar el usuario está quieto.
  /// Teléfono en la mano o en el bolsillo sin moverse: 0.05–0.5 m/s².
  final double stationaryStdMax;

  /// Por encima de esta desviación estándar el usuario está corriendo.
  /// Caminando: ~1.5–4.5 m/s²; corriendo: ~6–12 m/s².
  final double runningStdMin;

  /// Debounce: tiempo que un nuevo estado debe mantenerse estable antes de
  /// anunciarlo por voz. 1 s ≈ 2 pasos caminando / 3 corriendo: descarta
  /// picos sueltos y, sumado a la ventana de 1.5 s, deja el peor caso en
  /// ~2.4 s + ~0.3 s del TTS, por debajo del límite de 3 s del reto.
  final int debounceMs;

  // ─────────────── Detección de caída ───────────────

  /// Umbral de impacto (pico de magnitud). 2.5 g ≈ 24.5 m/s².
  final double impactThreshold;

  /// Cambio mínimo de orientación (ángulo entre el vector de gravedad antes
  /// y después del impacto) para considerar que la persona cambió de postura.
  final double orientationChangeDeg;

  /// Inicio y fin de la ventana posterior al impacto que se analiza
  /// (se ignoran los primeros 400 ms de rebotes).
  final int postImpactStartMs;
  final int postImpactEndMs;

  /// Después del impacto la persona debe quedar relativamente quieta.
  final double postImpactStdMax;

  /// Ventana previa al impacto para medir la orientación inicial.
  final int preImpactStartMs;
  final int preImpactEndMs;

  /// Tiempo mínimo entre dos detecciones de caída.
  final int fallCooldownMs;

  const DetectionConfig({
    this.windowMs = 1500,
    this.evaluationPeriodMs = 200,
    this.stationaryStdMax = 1.0,
    this.runningStdMin = 5.5,
    this.debounceMs = 1000,
    this.impactThreshold = 2.5 * g,
    this.orientationChangeDeg = 45,
    this.postImpactStartMs = 400,
    this.postImpactEndMs = 1400,
    this.postImpactStdMax = 2.5,
    this.preImpactStartMs = 1500,
    this.preImpactEndMs = 300,
    this.fallCooldownMs = 10000,
  });

  /// Latencia máxima teórica entre un cambio real de actividad y el inicio
  /// del aviso de voz (sin contar los ~0.3 s del motor TTS).
  int get worstCaseLatencyMs => windowMs + debounceMs;

  DetectionConfig copyWith({
    double? stationaryStdMax,
    double? runningStdMin,
    int? debounceMs,
    double? impactThreshold,
    double? orientationChangeDeg,
  }) {
    return DetectionConfig(
      windowMs: windowMs,
      evaluationPeriodMs: evaluationPeriodMs,
      stationaryStdMax: stationaryStdMax ?? this.stationaryStdMax,
      runningStdMin: runningStdMin ?? this.runningStdMin,
      debounceMs: debounceMs ?? this.debounceMs,
      impactThreshold: impactThreshold ?? this.impactThreshold,
      orientationChangeDeg: orientationChangeDeg ?? this.orientationChangeDeg,
      postImpactStartMs: postImpactStartMs,
      postImpactEndMs: postImpactEndMs,
      postImpactStdMax: postImpactStdMax,
      preImpactStartMs: preImpactStartMs,
      preImpactEndMs: preImpactEndMs,
      fallCooldownMs: fallCooldownMs,
    );
  }

  @override
  List<Object?> get props => [
        windowMs,
        evaluationPeriodMs,
        stationaryStdMax,
        runningStdMin,
        debounceMs,
        impactThreshold,
        orientationChangeDeg,
        postImpactStartMs,
        postImpactEndMs,
        postImpactStdMax,
        preImpactStartMs,
        preImpactEndMs,
        fallCooldownMs,
      ];
}
