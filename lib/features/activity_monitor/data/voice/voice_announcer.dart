import 'package:flutter_tts/flutter_tts.dart';

/// Envuelve flutter_tts y elige una voz en español disponible en el equipo.
class VoiceAnnouncer {
  final FlutterTts _tts = FlutterTts();

  static const List<String> _spanishCandidates = [
    'es-EC',
    'es-419',
    'es-US',
    'es-ES',
    'es',
  ];

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    for (final code in _spanishCandidates) {
      final available = await _tts.isLanguageAvailable(code);
      if (available == true || available == 1) {
        await _tts.setLanguage(code);
        break;
      }
    }

    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _initialized = true;
  }

  Future<void> speak(String text) async {
    if (!_initialized) await init();
    await _tts.stop(); // el aviso más reciente tiene prioridad
    await _tts.speak(text);
  }

  Future<void> dispose() => _tts.stop();
}
