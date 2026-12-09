enum MovementActivity {
  still('Quieto', 'Estás quieto'),
  walking('Caminando', 'Cambiaste a caminata'),
  running('Corriendo', 'Estás corriendo');

  const MovementActivity(this.label, this.announcement);

  /// Texto en pantalla
  final String label;

  /// Frase que se dice en voz alta (español)
  final String announcement;
}
