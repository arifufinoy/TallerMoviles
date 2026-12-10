import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Avisos por voz con flutter_tts (usa el motor TTS del propio Android:
/// funciona sin internet y sin coste, ideal para campo traviesa).
abstract class VoiceDataSource {
  /// Configura el idioma. Devuelve el locale usado o `null` si el teléfono
  /// no tiene voz en español instalada.
  Future<String?> init();

  /// Dice [text] interrumpiendo cualquier aviso anterior: el aviso más
  /// reciente es siempre el que importa.
  Future<void> speak(String text);

  Future<void> stop();
}

class VoiceDataSourceImpl implements VoiceDataSource {
  final FlutterTts _tts = FlutterTts();
  bool _initialized = false;
  String? _locale;

  /// Locales en orden de preferencia (Latinoamérica primero; el teléfono
  /// puede tener solo uno de ellos).
  static const _spanishLocales = ['es-US', 'es-MX', 'es-ES', 'es'];

  @override
  Future<String?> init() async {
    if (_initialized) return _locale;
    for (final locale in _spanishLocales) {
      try {
        final available = await _tts.isLanguageAvailable(locale);
        if (available == true) {
          await _tts.setLanguage(locale);
          _locale = locale;
          break;
        }
      } catch (e) {
        debugPrint('TTS: $locale no disponible ($e)');
      }
    }
    // Aunque no se confirme, pedimos español: muchos motores lo aceptan.
    _locale ??= await _tts.setLanguage('es-ES') == 1 ? 'es-ES' : null;

    await _tts.setSpeechRate(0.5); // ritmo normal y claro
    await _tts.setVolume(1.0); // al máximo: se usa al aire libre
    await _tts.setPitch(1.0);
    // No esperamos a que termine de hablar: un aviso nuevo no debe
    // quedar retrasado por el anterior (requisito de máx. 3 s).
    await _tts.awaitSpeakCompletion(false);
    _initialized = true;
    return _locale;
  }

  @override
  Future<void> speak(String text) async {
    if (!_initialized) await init();
    await _tts.stop();
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();
}
