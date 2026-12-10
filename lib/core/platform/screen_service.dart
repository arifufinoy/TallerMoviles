import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'platform_channels.dart';

/// Mantiene la pantalla encendida mientras el detector está activo
/// (MethodChannel → FLAG_KEEP_SCREEN_ON en MainActivity).
class ScreenService {
  final MethodChannel _channel = const MethodChannel(PlatformChannels.screen);

  Future<void> keepScreenOn(bool enable) async {
    try {
      await _channel.invokeMethod('keepScreenOn', {'enable': enable});
    } on PlatformException catch (e) {
      debugPrint('No se pudo cambiar el estado de la pantalla: ${e.message}');
    } on MissingPluginException {
      // Plataformas sin implementación (tests, iOS): no hacemos nada.
    }
  }
}
