// Definición de la API nativa con Pigeon.
//
// Pigeon genera, a partir de este archivo, el código Dart y Kotlin con
// tipos seguros que antes escribíamos a mano con MethodChannel:
//   - nombres de canal y de métodos ya no son strings sueltos,
//   - los argumentos y respuestas son clases, no Map<String, dynamic>.
//
// Para regenerar (lo hace configurar_proyecto.bat):
//   dart run pigeon --input pigeons/device_api.dart
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/platform/device_api.g.dart',
    dartOptions: DartOptions(),
    kotlinOut: 'android/app/src/main/kotlin/com/tuinstituto/fitness_tracker/DeviceApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.tuinstituto.fitness_tracker'),
    dartPackageName: 'fitness_tracker',
  ),
)
/// Estado del lector biométrico del dispositivo.
enum BiometricStatus {
  /// Hay sensor y al menos una huella registrada.
  available,

  /// El dispositivo no tiene sensor biométrico.
  noHardware,

  /// Hay sensor, pero el usuario no registró ninguna huella.
  notEnrolled,

  /// El sensor existe pero no se puede usar ahora (bloqueado, ocupado...).
  unavailable,
}

/// Resultado de un intento de autenticación.
class BiometricResult {
  BiometricResult({required this.success, required this.message});

  bool success;
  String message;
}

/// Autenticación biométrica (implementada en MainActivity.kt).
@HostApi()
abstract class BiometricHostApi {
  BiometricStatus checkBiometricSupport();

  /// Muestra el diálogo del sistema. Es asíncrono: responde cuando el
  /// usuario pone el dedo o cancela (en Kotlin es una función `suspend`).
  @async
  BiometricResult authenticate(String title, String subtitle);
}

/// Utilidades de pantalla para el detector de actividad.
@HostApi()
abstract class ScreenHostApi {
  /// Mantiene la pantalla encendida mientras se entrena.
  void keepScreenOn(bool enable);
}
