package com.tuinstituto.fitness_tracker

import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import kotlin.coroutines.resume
import kotlinx.coroutines.suspendCancellableCoroutine

/**
 * MainActivity
 *
 * Versión 2: ya NO registra MethodChannel/EventChannel a mano.
 *  - Biometría  → Pigeon (BiometricHostApi, código generado en DeviceApi.g.kt)
 *  - Pantalla   → Pigeon (ScreenHostApi)
 *  - GPS        → plugin geolocator (no necesita código nativo)
 *  - Sensores   → plugin sensors_plus (no necesita código nativo)
 *
 * Se mantiene FlutterFragmentActivity porque BiometricPrompt necesita
 * una FragmentActivity.
 */
class MainActivity : FlutterFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        // setUp registra los canales generados por Pigeon
        BiometricHostApi.setUp(messenger, BiometricApiImpl(this))
        ScreenHostApi.setUp(messenger, ScreenApiImpl(this))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        BiometricHostApi.setUp(messenger, null)
        ScreenHostApi.setUp(messenger, null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

/**
 * Implementación de la interfaz que genera Pigeon a partir de
 * pigeons/device_api.dart. Si cambias la definición y vuelves a generar,
 * el compilador te obliga a actualizar esta clase (tipos seguros).
 */
private class BiometricApiImpl(
    private val activity: FlutterFragmentActivity
) : BiometricHostApi {

    override fun checkBiometricSupport(): BiometricStatus {
        val result = BiometricManager.from(activity)
            .canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        return when (result) {
            BiometricManager.BIOMETRIC_SUCCESS -> BiometricStatus.AVAILABLE
            BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE -> BiometricStatus.NO_HARDWARE
            BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> BiometricStatus.NOT_ENROLLED
            else -> BiometricStatus.UNAVAILABLE
        }
    }

    /**
     * Con @async Pigeon genera una función `suspend`: convertimos los
     * callbacks de BiometricPrompt en un único resultado con
     * suspendCancellableCoroutine. Pigeon la ejecuta en el hilo principal,
     * que es donde BiometricPrompt debe crearse.
     */
    override suspend fun authenticate(title: String, subtitle: String): BiometricResult =
        suspendCancellableCoroutine { continuation ->
            val executor = ContextCompat.getMainExecutor(activity)

            val callback = object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    result: BiometricPrompt.AuthenticationResult
                ) {
                    if (continuation.isActive) {
                        continuation.resume(
                            BiometricResult(success = true, message = "Autenticación exitosa")
                        )
                    }
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (continuation.isActive) {
                        continuation.resume(
                            BiometricResult(success = false, message = errString.toString())
                        )
                    }
                }

                override fun onAuthenticationFailed() {
                    // Huella no reconocida: el diálogo sigue abierto y el
                    // usuario puede reintentar, así que no respondemos aún.
                }
            }

            val prompt = BiometricPrompt(activity, executor, callback)
            val info = BiometricPrompt.PromptInfo.Builder()
                .setTitle(title)
                .setSubtitle(subtitle)
                .setDescription("Coloca tu dedo en el sensor")
                .setNegativeButtonText("Cancelar")
                .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
                .build()

            continuation.invokeOnCancellation { prompt.cancelAuthentication() }
            prompt.authenticate(info)
        }
}

private class ScreenApiImpl(
    private val activity: FlutterFragmentActivity
) : ScreenHostApi {
    override fun keepScreenOn(enable: Boolean) {
        activity.runOnUiThread {
            if (enable) {
                activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }
}
