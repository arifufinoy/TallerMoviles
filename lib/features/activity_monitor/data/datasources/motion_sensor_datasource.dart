import 'package:permission_handler/permission_handler.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../domain/entities/motion_activity.dart';

/// Acceso a los datos crudos del acelerómetro mediante el plugin
/// sensors_plus (ya no usamos Platform Channels propios).
abstract class MotionSensorDataSource {
  /// Stream de muestras a ~50 Hz (m/s², incluye la gravedad).
  Stream<AccelSample> get accelerometer;

  /// Solicita en tiempo de ejecución los permisos relacionados con sensores.
  Future<bool> requestPermissions();
}

class MotionSensorDataSourceImpl implements MotionSensorDataSource {
  @override
  Stream<AccelSample> get accelerometer {
    // SensorInterval.gameInterval = 20 ms ≈ 50 Hz.
    // Un paso dura ~500 ms y un impacto de caída 20-100 ms: 50 Hz captura
    // ambos sin gastar batería como el modo "fastest" (~200+ Hz).
    // Se usa accelerometer (con gravedad) y no userAccelerometer porque la
    // detección de caída necesita el vector de gravedad para medir el cambio
    // de orientación.
    return accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).map((e) => AccelSample(DateTime.now(), e.x, e.y, e.z));
  }

  @override
  Future<bool> requestPermissions() async {
    // ACTIVITY_RECOGNITION (Android 10+, permiso "peligroso"): datos de
    // actividad física del usuario. Se solicita antes de iniciar el sensor.
    final activity = await Permission.activityRecognition.request();

    // BODY_SENSORS: el acelerómetro no lo necesita y en Android 16+ ya no se
    // concede de esta forma, así que se pide pero no se exige (igual que en
    // la parte básica del taller).
    await Permission.sensors.request();

    return activity.isGranted;
  }
}
