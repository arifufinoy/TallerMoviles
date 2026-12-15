import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'device_api.g.dart';

/// Mantiene la pantalla encendida mientras el detector está activo.
/// Usa la API generada por Pigeon (ScreenHostApi) en lugar de un
/// MethodChannel escrito a mano.
class ScreenService {
  final ScreenHostApi _api;

  ScreenService({ScreenHostApi? api}) : _api = api ?? ScreenHostApi();

  Future<void> keepScreenOn(bool enable) async {
    try {
      await _api.keepScreenOn(enable);
    } on PlatformException catch (e) {
      debugPrint('No se pudo cambiar el estado de la pantalla: ${e.message}');
    } on MissingPluginException {
      // Tests o plataformas sin implementación: no hacemos nada.
    }
  }
}
