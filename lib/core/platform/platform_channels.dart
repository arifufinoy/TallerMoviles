/// Constantes para los nombres de Platform Channels
/// Centralizar nombres evita errores de tipeo
class PlatformChannels {
  // Prevenir instanciación
  PlatformChannels._();

  static const String biometric = 'com.tuinstituto.fitness/biometric';
  static const String accelerometer = 'com.tuinstituto.fitness/accelerometer';
  static const String gps = 'com.tuinstituto.fitness/gps';

  /// (Reto) Mantener la pantalla encendida mientras el detector está activo.
  /// Durante la demostración en campo traviesa la pantalla no debe
  /// apagarse, porque Android pausa la Activity y los avisos se pierden.
  static const String screen = 'com.tuinstituto.fitness/screen';
}
