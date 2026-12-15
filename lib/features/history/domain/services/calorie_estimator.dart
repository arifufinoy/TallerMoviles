import '../entities/activity_record.dart';

/// Estimación de calorías con METs (Compendium of Physical Activities):
///   kcal = MET × peso (kg) × horas
///
/// Es una aproximación para el historial, no un valor médico.
class CalorieEstimator {
  CalorieEstimator._();

  /// Peso de referencia cuando no se conoce el del deportista.
  static const double defaultWeightKg = 70;

  static double met(ActivityType type) {
    switch (type) {
      case ActivityType.walking:
        return 3.5; // caminar ~5 km/h
      case ActivityType.running:
        return 9.8; // correr ~10 km/h
      case ActivityType.mixed:
        return 6.0; // alternar caminar y trotar
      case ActivityType.other:
        return 4.0;
    }
  }

  static int estimate(
    ActivityType type,
    Duration duration, {
    double weightKg = defaultWeightKg,
  }) {
    final hours = duration.inSeconds / 3600;
    return (met(type) * weightKg * hours).round();
  }
}
