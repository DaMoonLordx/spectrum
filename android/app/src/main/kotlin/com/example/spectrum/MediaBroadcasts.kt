package com.example.spectrum

import android.app.Application
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build

/// Escucha los avisos que mandan Spotify (si la persona activa "Device Broadcast Status"
/// en los ajustes de Spotify) y otros reproductores clásicos. NO necesita ningún
/// permiso especial, por eso Play Protect no bloquea el APK.
/// Se registra al arrancar el proceso (un receptor declarado en el manifiesto ya no
/// recibe estos avisos en Android modernos).
object MediaBroadcasts {
    private var registered = false

    private var title = ""
    private var artist = ""
    private var album: String? = null
    private var durationMs: Long = 0
    private var id: String? = null
    private var playing = false
    private var source = ""

    private val actions = listOf(
        "com.spotify.music.metadatachanged",
        "com.spotify.music.playbackstatechanged",
        "com.spotify.music.queuechanged",
        "com.android.music.metachanged",
        "com.android.music.playstatechanged",
    )

    fun register(app: Application) {
        if (registered) return
        registered = true
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                try {
                    handle(intent)
                } catch (e: Exception) {
                    // Un aviso raro no debe tumbar la app.
                }
            }
        }
        val filter = IntentFilter().apply { actions.forEach { addAction(it) } }
        if (Build.VERSION.SDK_INT >= 33) {
            app.registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
        } else {
            app.registerReceiver(receiver, filter)
        }
    }

    @Synchronized
    private fun handle(i: Intent) {
        val action = i.action ?: return
        NowPlayingBridge.sawBroadcast = true
        val spotify = action.startsWith("com.spotify.music.")
        source = if (spotify) "com.spotify.music" else "otro"

        i.getStringExtra("track")?.let { title = it.trim() }
        i.getStringExtra("artist")?.let { artist = it.trim() }
        if (i.hasExtra("album")) album = i.getStringExtra("album")
        i.getStringExtra("id")?.let { id = it }
        (i.extras?.get("length") as? Number)?.let { durationMs = it.toLong() }

        if (i.hasExtra("playing")) {
            playing = i.getBooleanExtra("playing", playing)
        } else if (action.endsWith("metadatachanged") || action.endsWith("metachanged")) {
            playing = true // empezó una canción nueva
        }

        val trackId = id
        val notMusic = trackId != null && spotify && !trackId.startsWith("spotify:track:")
        val ad = title.equals("Advertisement", true) || artist.equals("Spotify", true)
        if (playing && title.isNotEmpty() && artist.isNotEmpty() && !notMusic && !ad) {
            NowPlayingBridge.setBroadcast(
                mapOf(
                    "title" to title,
                    "artist" to artist,
                    "album" to album,
                    "durationMs" to (if (durationMs > 0) durationMs else null),
                    "app" to source,
                    "spotifyId" to trackId?.takeIf { it.startsWith("spotify:track:") }
                        ?.substringAfterLast(":"),
                )
            )
        } else {
            NowPlayingBridge.setBroadcast(null)
        }
    }
}
