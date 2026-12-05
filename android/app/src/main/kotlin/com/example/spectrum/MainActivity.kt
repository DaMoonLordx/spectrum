package com.example.spectrum

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "spectrum/now_playing").setMethodCallHandler { call, result ->
            when (call.method) {
                // Los avisos de Spotify van siempre incluidos (MediaBroadcasts).
                "isAvailable" -> result.success(true)
                "status" -> result.success(
                    mapOf(
                        "listenerDeclared" to isListenerDeclared(),
                        "listenerEnabled" to isListenerEnabled(),
                        "sawBroadcast" to NowPlayingBridge.sawBroadcast,
                    )
                )
                "isEnabled" -> result.success(
                    isListenerEnabled() || NowPlayingBridge.sawBroadcast
                )
                "openSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                    result.success(true)
                }
                "current" -> result.success(NowPlayingBridge.current)
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "spectrum/widget").setMethodCallHandler { call, result ->
            when (call.method) {
                "update" -> {
                    val args = call.arguments as? Map<*, *>
                    val json = args?.get("json") as? String
                    val covers = args?.get("covers") as? List<*>
                    getSharedPreferences(SpectrumWidgetProvider.PREFS, MODE_PRIVATE)
                        .edit().putString(SpectrumWidgetProvider.KEY, json).apply()
                    // Portadas ya descargadas por la app: se guardan para dibujarlas en el widget.
                    for (i in 0 until 2) {
                        val file = SpectrumWidgetProvider.coverFile(applicationContext, i)
                        val bytes = covers?.getOrNull(i) as? ByteArray
                        try {
                            if (bytes != null) file.writeBytes(bytes) else file.delete()
                        } catch (e: Exception) {
                        }
                    }
                    SpectrumWidgetProvider.refreshAll(applicationContext)
                    result.success(true)
                }
                "hasWidget" -> result.success(widgetIds().isNotEmpty())
                "pinWidget" -> {
                    // Android muestra su propia ventana para agregar el widget con un toque.
                    val m = AppWidgetManager.getInstance(this)
                    val ok = Build.VERSION.SDK_INT >= 26 && m.isRequestPinAppWidgetSupported
                    if (ok) {
                        m.requestPinAppWidget(
                            ComponentName(this, SpectrumWidgetProvider::class.java), null, null
                        )
                    }
                    result.success(ok)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "spectrum/now_playing/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NowPlayingBridge.sink = { events?.success(it) }
                }

                override fun onCancel(arguments: Any?) {
                    NowPlayingBridge.sink = null
                }
            }
        )
    }

    private fun widgetIds(): IntArray = AppWidgetManager.getInstance(this)
        .getAppWidgetIds(ComponentName(this, SpectrumWidgetProvider::class.java))

    /// ¿Esta compilación incluye el servicio de "Acceso a notificaciones"? (solo con
    /// CON_NOTIFICACIONES=1; los APK para compartir no lo traen)
    private fun isListenerDeclared(): Boolean = try {
        packageManager.getServiceInfo(ComponentName(this, NowPlayingListener::class.java), 0)
        true
    } catch (e: Exception) {
        false
    }

    /// ¿Dio la persona el permiso de "Acceso a notificaciones" a Spectrum?
    private fun isListenerEnabled(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
            ?: return false
        return flat.split(":").any {
            ComponentName.unflattenFromString(it)?.packageName == packageName
        }
    }
}
