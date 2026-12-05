package com.example.spectrum

import android.os.Handler
import android.os.Looper

/// Puente entre lo nativo y Flutter. Junta dos fuentes de "lo que suena":
///  - los avisos (broadcast) de Spotify y reproductores clásicos (sin permisos especiales);
///  - el servicio de "Acceso a notificaciones" (solo en compilaciones que lo incluyen).
/// Manda el último valor a Flutter cuando cambia.
object NowPlayingBridge {
    @Volatile
    var current: Map<String, Any?>? = null

    @Volatile
    var sink: ((Map<String, Any?>?) -> Unit)? = null

    /// ¿Ya llegó algún aviso de Spotify? (señal de que "Device Broadcast Status" está activo)
    @Volatile
    var sawBroadcast: Boolean = false

    private var fromListener: Map<String, Any?>? = null
    private var fromBroadcast: Map<String, Any?>? = null
    private val main = Handler(Looper.getMainLooper())

    @Synchronized
    fun setListener(value: Map<String, Any?>?) {
        fromListener = value
        recompute()
    }

    @Synchronized
    fun setBroadcast(value: Map<String, Any?>?) {
        fromBroadcast = value
        recompute()
    }

    private fun recompute() {
        val value = fromBroadcast ?: fromListener
        if (value == current) return
        current = value
        val s = sink ?: return
        main.post { s(value) }
    }
}
