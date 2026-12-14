/// Constantes para los nombres de Platform Channels.
/// Centralizar nombres evita errores de tipeo.
/// Solo queda el canal de GPS; biometría (Pigeon) y acelerómetro (sensors_plus) ya no lo usan.
class PlatformChannels {
  // Prevenir instanciación
  PlatformChannels._();

  static const String gps = 'com.tuinstituto.fitness/gps';
}