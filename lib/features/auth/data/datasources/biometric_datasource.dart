import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/platform/device_api.g.dart';
import '../../domain/entities/auth_result.dart';

/// DataSource de autenticación biométrica.
///
/// v2: usa **Pigeon**. Antes llamábamos a
///   `MethodChannel('...').invokeMethod<bool>('authenticate')`
/// con el nombre del método como string y sin tipos. Ahora `BiometricHostApi`
/// es código generado a partir de pigeons/device_api.dart: si el método o sus
/// parámetros no coinciden con Kotlin, el proyecto no compila.
abstract class BiometricDataSource {
  Future<BiometricSupport> checkSupport();
  Future<AuthResult> authenticate();
}

class BiometricDataSourceImpl implements BiometricDataSource {
  final BiometricHostApi _api;

  BiometricDataSourceImpl({BiometricHostApi? api})
    : _api = api ?? BiometricHostApi();

  @override
  Future<BiometricSupport> checkSupport() async {
    try {
      final status = await _api.checkBiometricSupport();
      switch (status) {
        case BiometricStatus.available:
          return BiometricSupport.available;
        case BiometricStatus.noHardware:
          return BiometricSupport.noHardware;
        case BiometricStatus.notEnrolled:
          return BiometricSupport.notEnrolled;
        case BiometricStatus.unavailable:
          return BiometricSupport.unavailable;
      }
    } on PlatformException catch (e) {
      debugPrint('Error verificando biometría: ${e.message}');
      return BiometricSupport.unavailable;
    }
  }

  @override
  Future<AuthResult> authenticate() async {
    try {
      final result = await _api.authenticate(
        'Autenticación Biométrica',
        'Usa tu huella dactilar',
      );
      return AuthResult(success: result.success, message: result.message);
    } on PlatformException catch (e) {
      return AuthResult(success: false, message: 'Error: ${e.message}');
    }
  }
}
