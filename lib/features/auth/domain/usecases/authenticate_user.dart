import '../entities/auth_result.dart';
import '../../data/datasources/biometric_datasource.dart';

/// Use Case: lógica de negocio de autenticación
class AuthenticateUser {
  final BiometricDataSource dataSource;

  AuthenticateUser(this.dataSource);

  Future<AuthResult> call() async {
    // Verificar si el dispositivo soporta biometría (mensajes específicos
    // gracias al enum tipado de Pigeon)
    switch (await dataSource.checkSupport()) {
      case BiometricSupport.available:
        return dataSource.authenticate();
      case BiometricSupport.noHardware:
        return const AuthResult(
          success: false,
          message: 'Este dispositivo no tiene lector de huella.',
        );
      case BiometricSupport.notEnrolled:
        return const AuthResult(
          success: false,
          message:
              'No hay huellas registradas. Agrega una en Ajustes › Seguridad.',
        );
      case BiometricSupport.unavailable:
        return const AuthResult(
          success: false,
          message: 'El lector de huella no está disponible ahora.',
        );
    }
  }
}
