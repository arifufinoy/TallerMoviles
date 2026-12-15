import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'accel_sample.dart';

/// Acceso al acelerómetro con el plugin sensors_plus.
///
/// Reemplaza al EventChannel 'com.tuinstituto.fitness/accelerometer' que
/// antes registrábamos a mano en MainActivity: el plugin ya implementa el
/// SensorEventListener nativo y nos da un Stream de Dart.
abstract class MotionSensorDataSource {
  /// Muestras a ~50 Hz (m/s², incluye la gravedad).
  Stream<AccelSample> get accelerometer;

  /// Solicita en tiempo de ejecución el permiso de actividad física.
  Future<bool> requestPermissions();
}

class MotionSensorDataSourceImpl implements MotionSensorDataSource {
  @override
  Stream<AccelSample> get accelerometer {
    // gameInterval = 20 ms ≈ 50 Hz: un paso dura ~500 ms y un impacto de
    // caída 20-100 ms; 50 Hz captura ambos sin gastar batería de más.
    // Se usa el acelerómetro CON gravedad porque la detección de caída
    // necesita el vector de gravedad para medir el cambio de orientación.
    return accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval)
        .map((e) => AccelSample(DateTime.now(), e.x, e.y, e.z));
  }

  @override
  Future<bool> requestPermissions() async {
    // ACTIVITY_RECOGNITION (Android 10+, permiso peligroso).
    final status = await Permission.activityRecognition.request();
    return status.isGranted;
  }
}
