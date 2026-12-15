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
  /// magnitud. 1.5 s contiene ~3 pasos caminando y ~4-5 corriendo.
  final int windowMs;

  /// Cada cuánto se clasifica la ventana (5 veces por segundo).
  final int evaluationPeriodMs;

  /// Por debajo de esta desviación estándar el usuario está quieto.
  /// v2: subido de 1.0 a 1.2 porque mover el teléfono en la mano
  /// (sin caminar) llegaba a 1.0 y se anunciaba "caminando".
  final double stationaryStdMax;

  /// Por encima de esta desviación estándar el usuario está corriendo.
  final double runningStdMin;

  /// v2 (cadencia): para decir "caminando" o "corriendo" además hace falta
  /// un ritmo de pasos real: al menos [minStepsForMovement] pasos en los
  /// últimos [cadenceWindowMs]. Agitar o girar el teléfono produce
  /// movimiento pero no pasos regulares, así que ya no cuenta como caminar.
  final int cadenceWindowMs;
  final int minStepsForMovement;

  /// v2: también es "corriendo" si hay ≥ [runningMinSteps] pasos en
  /// [runningCadenceWindowMs] (7 en 3 s ≈ 140 pasos/min). Caminar rápido
  /// ronda 120–130 pasos/min y correr 150–180, así la cadencia separa ambos
  /// aunque la intensidad (std) quede cerca del umbral.
  final int runningCadenceWindowMs;
  final int runningMinSteps;

  /// Debounce: tiempo que un nuevo estado debe mantenerse estable antes de
  /// anunciarlo. 1 s ≈ 2 pasos caminando / 3 corriendo: descarta picos
  /// sueltos y deja el peor caso por debajo del límite de 3 s del reto.
  final int debounceMs;

  // ─────────────── Detección de caída ───────────────

  /// Umbral de impacto (pico de magnitud).
  /// v2: bajado de 2.5 g a 1.8 g. Muchos teléfonos usan un acelerómetro
  /// configurado a ±2 g / ±4 g y el pico real queda recortado; con 2.5 g la
  /// caída nunca se detectaba. Las condiciones de orientación y reposo
  /// siguen descartando los golpes al correr.
  final double impactThreshold;

  /// v2 (caída libre): si antes del golpe hubo una caída libre
  /// (|a| < [freeFallThreshold] durante ≥ [freeFallMinMs]), basta un
  /// impacto más suave ([softImpactThreshold]), p. ej. caer sobre pasto.
  final double freeFallThreshold;
  final int freeFallMinMs;
  final double softImpactThreshold;

  /// Cambio mínimo de orientación (ángulo entre el vector de gravedad antes
  /// y después del impacto). v2: 45° → 35°.
  final double orientationChangeDeg;

  /// Ventana posterior al impacto que se analiza (se ignoran los rebotes).
  final int postImpactStartMs;
  final int postImpactEndMs;

  /// Después del impacto la persona debe quedar relativamente quieta.
  /// v2: 2.5 → 3.0 m/s² (acomodarse en el suelo ya no lo invalida).
  final double postImpactStdMax;

  /// Ventana previa al impacto para medir la orientación inicial.
  final int preImpactStartMs;
  final int preImpactEndMs;

  /// Tiempo mínimo entre dos detecciones de caída.
  final int fallCooldownMs;

  const DetectionConfig({
    this.windowMs = 1500,
    this.evaluationPeriodMs = 200,
    this.stationaryStdMax = 1.2,
    this.runningStdMin = 5.5,
    this.cadenceWindowMs = 2000,
    this.minStepsForMovement = 3,
    this.runningCadenceWindowMs = 3000,
    this.runningMinSteps = 7,
    this.debounceMs = 1000,
    this.impactThreshold = 1.8 * g,
    this.freeFallThreshold = 0.5 * g,
    this.freeFallMinMs = 80,
    this.softImpactThreshold = 1.4 * g,
    this.orientationChangeDeg = 35,
    this.postImpactStartMs = 500,
    this.postImpactEndMs = 1500,
    this.postImpactStdMax = 3.0,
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
      cadenceWindowMs: cadenceWindowMs,
      minStepsForMovement: minStepsForMovement,
      runningCadenceWindowMs: runningCadenceWindowMs,
      runningMinSteps: runningMinSteps,
      debounceMs: debounceMs ?? this.debounceMs,
      impactThreshold: impactThreshold ?? this.impactThreshold,
      freeFallThreshold: freeFallThreshold,
      freeFallMinMs: freeFallMinMs,
      softImpactThreshold: softImpactThreshold,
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
    cadenceWindowMs,
    minStepsForMovement,
    runningCadenceWindowMs,
    runningMinSteps,
    debounceMs,
    impactThreshold,
    freeFallThreshold,
    freeFallMinMs,
    softImpactThreshold,
    orientationChangeDeg,
    postImpactStartMs,
    postImpactEndMs,
    postImpactStdMax,
    preImpactStartMs,
    preImpactEndMs,
    fallCooldownMs,
  ];
}
