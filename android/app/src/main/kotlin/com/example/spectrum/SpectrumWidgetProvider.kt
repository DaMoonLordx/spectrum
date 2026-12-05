package com.example.spectrum

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.io.File
import kotlin.math.roundToInt

/// Widget de la pantalla principal: las personas con más sintonía contigo (con una
/// barra) y las canciones que te mandaron (con su portada). Los datos y las portadas
/// los guarda la app (Flutter) cada vez que se abre o se actualiza.
class SpectrumWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, build(context))
    }

    companion object {
        const val PREFS = "spectrum_widget"
        const val KEY = "data"

        private class PersonRow(val row: Int, val avatar: Int, val name: Int, val detail: Int, val bar: Int)
        private class SongRow(val row: Int, val cover: Int, val title: Int, val artist: Int, val from: Int)

        private val PEOPLE = listOf(
            PersonRow(R.id.person_1_row, R.id.person_1_avatar, R.id.person_1_name, R.id.person_1_detail, R.id.person_1_bar),
            PersonRow(R.id.person_2_row, R.id.person_2_avatar, R.id.person_2_name, R.id.person_2_detail, R.id.person_2_bar),
            PersonRow(R.id.person_3_row, R.id.person_3_avatar, R.id.person_3_name, R.id.person_3_detail, R.id.person_3_bar),
        )
        private val SONGS = listOf(
            SongRow(R.id.song_1_row, R.id.song_1_cover, R.id.song_1_title, R.id.song_1_artist, R.id.song_1_from),
            SongRow(R.id.song_2_row, R.id.song_2_cover, R.id.song_2_title, R.id.song_2_artist, R.id.song_2_from),
        )

        private val AVATAR_COLORS = intArrayOf(
            0xFF8B5CF6.toInt(), 0xFFFF3FAE.toInt(), 0xFF22D3EE.toInt(),
            0xFFF59E0B.toInt(), 0xFF10B981.toInt(), 0xFFEF4444.toInt(),
        )

        fun coverFile(context: Context, index: Int) = File(context.filesDir, "widget_cover_$index.jpg")

        fun refreshAll(context: Context) {
            val m = AppWidgetManager.getInstance(context)
            val ids = m.getAppWidgetIds(ComponentName(context, SpectrumWidgetProvider::class.java))
            for (id in ids) m.updateAppWidget(id, build(context))
        }

        private fun openApp(context: Context): PendingIntent = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        private fun openUrl(context: Context, code: Int, url: String): PendingIntent =
            PendingIntent.getActivity(
                context, code,
                Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )

        // ------------------------------------------------------------ imágenes

        /// Círculo de color con la inicial de la persona.
        private fun avatar(name: String, size: Int = 96): Bitmap {
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            val color = AVATAR_COLORS[(name.hashCode() and 0x7fffffff) % AVATAR_COLORS.size]
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            paint.shader = LinearGradient(0f, 0f, size.toFloat(), size.toFloat(),
                color, Color.argb(255, 40, 20, 90), Shader.TileMode.CLAMP)
            c.drawCircle(size / 2f, size / 2f, size / 2f, paint)
            val text = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                this.color = Color.WHITE
                textSize = size * 0.46f
                textAlign = Paint.Align.CENTER
                isFakeBoldText = true
            }
            val letter = name.trim().firstOrNull()?.uppercaseChar()?.toString() ?: "?"
            c.drawText(letter, size / 2f, size / 2f - (text.ascent() + text.descent()) / 2f, text)
            return bmp
        }

        /// Portada cuadrada con esquinas redondeadas. Si no hay imagen, un degradado con ♪.
        private fun cover(file: File, size: Int = 160): Bitmap {
            val out = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = Canvas(out)
            val rect = RectF(0f, 0f, size.toFloat(), size.toFloat())
            val clip = Path().apply { addRoundRect(rect, size * 0.16f, size * 0.16f, Path.Direction.CW) }
            c.clipPath(clip)

            val src = decode(file, size)
            if (src != null) {
                val side = minOf(src.width, src.height)
                val left = (src.width - side) / 2
                val top = (src.height - side) / 2
                c.drawBitmap(src,
                    android.graphics.Rect(left, top, left + side, top + side),
                    android.graphics.Rect(0, 0, size, size), Paint(Paint.FILTER_BITMAP_FLAG))
            } else {
                val p = Paint(Paint.ANTI_ALIAS_FLAG)
                p.shader = LinearGradient(0f, 0f, size.toFloat(), size.toFloat(),
                    0xFF8B5CF6.toInt(), 0xFFFF3FAE.toInt(), Shader.TileMode.CLAMP)
                c.drawRect(rect, p)
                val t = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = Color.WHITE
                    textSize = size * 0.5f
                    textAlign = Paint.Align.CENTER
                }
                c.drawText("♪", size / 2f, size / 2f - (t.ascent() + t.descent()) / 2f, t)
            }
            return out
        }

        /// Lee la imagen reduciéndola (los widgets tienen un límite de memoria).
        private fun decode(file: File, target: Int): Bitmap? {
            if (!file.exists()) return null
            return try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(file.path, bounds)
                var sample = 1
                while (bounds.outWidth / (sample * 2) >= target && bounds.outHeight / (sample * 2) >= target) {
                    sample *= 2
                }
                BitmapFactory.decodeFile(file.path, BitmapFactory.Options().apply { inSampleSize = sample })
            } catch (e: Exception) {
                null
            }
        }

        // ------------------------------------------------------------ armado

        private fun build(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.widget_spectrum)
            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))

            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            val data = try {
                if (raw == null) null else JSONObject(raw)
            } catch (e: Exception) {
                null
            }
            val people = data?.optJSONArray("people")
            val songs = data?.optJSONArray("songs")
            val nPeople = minOf(people?.length() ?: 0, PEOPLE.size)
            val nSongs = minOf(songs?.length() ?: 0, SONGS.size)

            // ---- Personas con más sintonía: avatar + nombre + barra
            for (i in PEOPLE.indices) {
                val r = PEOPLE[i]
                if (i < nPeople) {
                    val p = people!!.getJSONObject(i)
                    val name = p.optString("name")
                    views.setImageViewBitmap(r.avatar, avatar(name))
                    views.setTextViewText(r.name, name)
                    views.setTextViewText(r.detail, p.optString("detail"))
                    val pct = (p.optDouble("ratio", 0.0) * 100).roundToInt().coerceIn(8, 100)
                    views.setProgressBar(r.bar, 100, pct, false)
                    views.setViewVisibility(r.row, View.VISIBLE)
                } else {
                    views.setViewVisibility(r.row, View.GONE)
                }
            }
            views.setViewVisibility(R.id.people_title, if (nPeople > 0) View.VISIBLE else View.GONE)

            // ---- Canciones que te mandaron: portada + título (al tocar, abre Spotify)
            for (i in SONGS.indices) {
                val r = SONGS[i]
                if (i < nSongs) {
                    val s = songs!!.getJSONObject(i)
                    views.setImageViewBitmap(r.cover, cover(coverFile(context, i)))
                    views.setTextViewText(r.title, s.optString("title"))
                    views.setTextViewText(r.artist, s.optString("artist"))
                    views.setTextViewText(r.from, "de ${s.optString("from")}")
                    val url = s.optString("url")
                    if (url.isNotEmpty()) {
                        views.setOnClickPendingIntent(r.row, openUrl(context, 10 + i, url))
                    }
                    views.setViewVisibility(r.row, View.VISIBLE)
                } else {
                    views.setViewVisibility(r.row, View.GONE)
                }
            }
            views.setViewVisibility(R.id.songs_title, if (nSongs > 0) View.VISIBLE else View.GONE)

            // ---- Sin datos todavía
            val empty = nPeople == 0 && nSongs == 0
            views.setViewVisibility(R.id.empty_text, if (empty) View.VISIBLE else View.GONE)
            views.setTextViewText(
                R.id.empty_text,
                if (data == null) "Abre Spectrum para ver tus coincidencias"
                else "Aún no hay coincidencias ni canciones nuevas"
            )
            return views
        }
    }
}
