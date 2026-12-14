import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../../core/pigeon/biometric_api.g.dart';
import '../../domain/entities/auth_result.dart';

/// DataSource de biometría. Ya no usa MethodChannel: habla con Android
/// a través de la interfaz generada por Pigeon.
abstract class BiometricDataSource {
  Future<bool> canAuthenticate();
  Future<AuthResult> authenticate();
}

class BiometricDataSourceImpl implements BiometricDataSource {
  final BiometricApi _api = BiometricApi();

  @override
  Future<bool> canAuthenticate() async {
    try {
      return await _api.checkBiometricSupport();
    } on PlatformException catch (e) {
      debugPrint('Error verificando biometría: ${e.message}');
      return false;
    }
  }

  @override
  Future<AuthResult> authenticate() async {
    try {
      final result = await _api.authenticate();
      return AuthResult(
        success: result.success,
        message: result.success
            ? 'Autenticación exitosa'
            : (result.message ?? 'Autenticación fallida'),
      );
    } on PlatformException catch (e) {
      return AuthResult(
        success: false,
        message: 'Error: ${e.message}',
      );
    }
  }
}