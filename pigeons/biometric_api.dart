import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/core/pigeon/biometric_api.g.dart',
    kotlinOut:
        'android/app/src/main/kotlin/com/tuinstituto/fitness_tracker/BiometricApi.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.tuinstituto.fitness_tracker'),
  ),
)

/// Resultado de la autenticación biométrica.
class BiometricResult {
  BiometricResult({required this.success, this.message});

  bool success;
  String? message;
}

/// Contrato entre Flutter y Android. Pigeon genera el código de ambos lados.
@HostApi()
abstract class BiometricApi {
  /// Síncrono: solo consulta si el hardware está disponible.
  bool checkBiometricSupport();

  /// Asíncrono: espera la respuesta del diálogo de huella.
  @async
  BiometricResult authenticate();
}