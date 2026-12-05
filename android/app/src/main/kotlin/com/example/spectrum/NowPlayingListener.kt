package com.example.spectrum

import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.service.notification.NotificationListenerService

/// Lee, con el permiso "Acceso a notificaciones", la canción que reproduce
/// otra app de música (Spotify, YouTube Music, etc.). No lee el contenido de
/// ninguna notificación: solo las sesiones de reproducción multimedia.
class NowPlayingListener : NotificationListenerService() {

    private var manager: MediaSessionManager? = null
    private val registered = mutableListOf<Pair<MediaController, MediaController.Callback>>()

    private val sessionsListener =
        MediaSessionManager.OnActiveSessionsChangedListener { controllers ->
            attach(controllers ?: emptyList())
        }

    override fun onListenerConnected() {
        super.onListenerConnected()
        val m = getSystemService(Context.MEDIA_SESSION_SERVICE) as MediaSessionManager
        manager = m
        val me = ComponentName(this, NowPlayingListener::class.java)
        try {
            m.addOnActiveSessionsChangedListener(sessionsListener, me)
            attach(m.getActiveSessions(me))
        } catch (e: SecurityException) {
            // Sin permiso todavía: se reintenta cuando Android vuelva a conectar el servicio.
        }
    }

    override fun onListenerDisconnected() {
        try {
            manager?.removeOnActiveSessionsChangedListener(sessionsListener)
        } catch (e: Exception) {
        }
        detachAll()
        NowPlayingBridge.setListener(null)
        super.onListenerDisconnected()
    }

    private fun detachAll() {
        for ((c, cb) in registered) {
            try {
                c.unregisterCallback(cb)
            } catch (e: Exception) {
            }
        }
        registered.clear()
    }

    private fun attach(controllers: List<MediaController>) {
        detachAll()
        for (c in controllers) {
            val cb = object : MediaController.Callback() {
                override fun onMetadataChanged(metadata: MediaMetadata?) = refresh()
                override fun onPlaybackStateChanged(state: PlaybackState?) = refresh()
                override fun onSessionDestroyed() = refresh()
            }
            try {
                c.registerCallback(cb)
                registered.add(c to cb)
            } catch (e: Exception) {
            }
        }
        refresh()
    }

    private fun refresh() {
        for ((c, _) in registered) {
            if (c.packageName !in MUSIC_APPS) continue
            if (c.playbackState?.state != PlaybackState.STATE_PLAYING) continue
            val md = c.metadata ?: continue
            val title = md.getString(MediaMetadata.METADATA_KEY_TITLE)?.trim().orEmpty()
            val artist = (md.getString(MediaMetadata.METADATA_KEY_ARTIST)
                ?: md.getString(MediaMetadata.METADATA_KEY_ALBUM_ARTIST))?.trim().orEmpty()
            if (title.isEmpty() || artist.isEmpty()) continue
            // Anuncios de Spotify y similares: no cuentan como canción.
            if (title.equals("Advertisement", true) || artist.equals("Spotify", true)) continue
            val duration = md.getLong(MediaMetadata.METADATA_KEY_DURATION)
            NowPlayingBridge.setListener(
                mapOf(
                    "title" to title,
                    "artist" to artist,
                    "album" to md.getString(MediaMetadata.METADATA_KEY_ALBUM),
                    "durationMs" to (if (duration > 0) duration else null),
                    "app" to c.packageName,
                )
            )
            return
        }
        NowPlayingBridge.setListener(null)
    }

    companion object {
        /// Apps de música que se tienen en cuenta (no videos ni juegos).
        private val MUSIC_APPS = setOf(
            "com.spotify.music",
            "com.google.android.apps.youtube.music",
            "com.apple.android.music",
            "deezer.android.app",
            "com.amazon.mp3",
            "com.soundcloud.android",
            "com.aspiro.tidal",
            "com.pandora.android",
            "com.qobuz.music",
            "com.google.android.music",
            "com.sec.android.app.music",
            "com.android.music",
            "com.motorola.music",
            "org.videolan.vlc",
            "com.jio.media.jiobeats",
            "com.gaana",
        )
    }
}
