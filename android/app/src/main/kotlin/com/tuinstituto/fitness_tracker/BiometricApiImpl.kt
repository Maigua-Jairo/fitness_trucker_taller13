package com.tuinstituto.fitness_tracker

import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume

/**
 * Implementación nativa de la interfaz generada por Pigeon.
 * Contiene la misma lógica de BiometricPrompt que antes estaba en MainActivity.
 */
class BiometricApiImpl(private val activity: FragmentActivity) : BiometricApi {

    private var inProgress = false

    override fun checkBiometricSupport(): Boolean {
        return BiometricManager.from(activity).canAuthenticate(
            BiometricManager.Authenticators.BIOMETRIC_STRONG
        ) == BiometricManager.BIOMETRIC_SUCCESS
    }

    override suspend fun authenticate(): BiometricResult {
        // Evita dos diálogos a la vez, como hacía el AUTH_IN_PROGRESS anterior
        if (inProgress) {
            throw IllegalStateException("Ya hay una autenticación en curso")
        }
        inProgress = true

        return suspendCancellableCoroutine { continuation ->
            val promptInfo = BiometricPrompt.PromptInfo.Builder()
                .setTitle("Autenticación Biométrica")
                .setSubtitle("Usa tu huella dactilar")
                .setDescription("Coloca tu dedo en el sensor")
                .setNegativeButtonText("Cancelar")
                .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
                .build()

            val prompt = BiometricPrompt(
                activity,
                ContextCompat.getMainExecutor(activity),
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                        inProgress = false
                        if (continuation.isActive) {
                            continuation.resume(
                                BiometricResult(success = true, message = "Autenticación exitosa")
                            )
                        }
                    }

                    override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                        inProgress = false
                        if (continuation.isActive) {
                            continuation.resume(
                                BiometricResult(success = false, message = errString.toString())
                            )
                        }
                    }

                    // onAuthenticationFailed no cierra el diálogo: el usuario puede reintentar
                }
            )

            // Si la corrutina se cancela desde Flutter/Android, libera la bandera
            continuation.invokeOnCancellation {
                inProgress = false
            }

            prompt.authenticate(promptInfo)
        }
    }
}