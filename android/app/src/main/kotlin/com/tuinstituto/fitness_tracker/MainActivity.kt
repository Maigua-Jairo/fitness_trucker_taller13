package com.tuinstituto.fitness_tracker

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * MainActivity: punto de entrada de la app.
 * Extiende FlutterFragmentActivity porque BiometricPrompt lo necesita.
 * Ya no tiene Platform Channels manuales: biometría (Pigeon), GPS (geolocator)
 * y acelerómetro (sensors_plus) se manejan desde Dart.
 */
class MainActivity : FlutterFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Biometría (Pigeon)
        BiometricApi.setUp(
            flutterEngine.dartExecutor.binaryMessenger,
            BiometricApiImpl(this)
        )
    }
}