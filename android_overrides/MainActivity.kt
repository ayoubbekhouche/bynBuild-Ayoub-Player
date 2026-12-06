package com.ayoub.ayoub_player

import android.content.ContentUris
import android.graphics.Bitmap
import android.media.audiofx.BassBoost
import android.media.audiofx.Virtualizer
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val pool = Executors.newFixedThreadPool(3)
    private val artPool = Executors.newSingleThreadExecutor()
    @Volatile private var epoch = 0
    private val failed = HashSet<String>()
    private var fxSession = 0
    private var bb: BassBoost? = null
    private var vz: Virtualizer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ayoub/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "query" -> {
                        val video = call.argument<Boolean>("video") == true
                        pool.execute {
                            try {
                                val list = query(video)
                                runOnUiThread { result.success(list) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("query", e.message, null) }
                            }
                        }
                    }
                    "thumb" -> {
                        val id = (call.argument<Number>("id") ?: 0).toLong()
                        val video = call.argument<Boolean>("video") == true
                        val px = (call.argument<Number>("size") ?: 160).toInt()
                        pool.execute {
                            var bytes: ByteArray? = null
                            try {
                                if (Build.VERSION.SDK_INT >= 29) {
                                    val base = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                                    else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
                                    val bmp = contentResolver.loadThumbnail(
                                        ContentUris.withAppendedId(base, id), Size(px, px), null)
                                    val o = ByteArrayOutputStream()
                                    bmp.compress(Bitmap.CompressFormat.JPEG, 85, o)
                                    bytes = o.toByteArray()
                                }
                            } catch (e: Exception) {
                            }
                            runOnUiThread { result.success(bytes) }
                        }
                    }
                    "artDir" -> {
                        val d = File(cacheDir, "art")
                        d.mkdirs()
                        result.success(d.absolutePath)
                    }
                    "art" -> {
                        val items = call.argument<List<Map<String, Any>>>("items") ?: emptyList()
                        val prio = call.argument<Boolean>("prio") == true
                        if (call.argument<Boolean>("reset") == true) epoch++
                        val my = epoch
                        val exec = if (prio) pool else artPool
                        exec.execute {
                            val dir = File(cacheDir, "art")
                            dir.mkdirs()
                            for (m in items) {
                                if (!prio && my != epoch) break
                                try {
                                    val key = m["key"] as String
                                    val f = File(dir, "$key.jpg")
                                    if (f.exists() || synchronized(failed) { failed.contains(key) }) continue
                                    if (Build.VERSION.SDK_INT >= 29) {
                                        val id = (m["id"] as Number).toLong()
                                        try {
                                            val bmp = contentResolver.loadThumbnail(
                                                ContentUris.withAppendedId(
                                                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id),
                                                Size(400, 400), null)
                                            f.outputStream().use { bmp.compress(Bitmap.CompressFormat.JPEG, 88, it) }
                                        } catch (e: Exception) {
                                            synchronized(failed) { failed.add(key) }
                                        }
                                    }
                                } catch (e: Exception) {
                                }
                            }
                            runOnUiThread { result.success(null) }
                        }
                    }
                    "fx" -> {
                        val s = (call.argument<Number>("session") ?: 0).toInt()
                        val on = call.argument<Boolean>("on") == true
                        val bass = (call.argument<Number>("bass") ?: 0).toInt()
                        val virt = (call.argument<Number>("virt") ?: 0).toInt()
                        try {
                            if (s != 0 && s != fxSession) {
                                try { bb?.release() } catch (e: Exception) {}
                                try { vz?.release() } catch (e: Exception) {}
                                bb = null
                                vz = null
                                fxSession = s
                                try { bb = BassBoost(0, s) } catch (e: Exception) {}
                                try { vz = Virtualizer(0, s) } catch (e: Exception) {}
                            }
                            bb?.let {
                                if (it.getStrengthSupported()) it.setStrength(bass.toShort())
                                it.setEnabled(on && bass > 0)
                            }
                            vz?.let {
                                if (it.getStrengthSupported()) it.setStrength(virt.toShort())
                                it.setEnabled(on && virt > 0)
                            }
                        } catch (e: Exception) {
                        }
                        result.success(null)
                    }
                    "wake" -> {
                        val on = call.argument<Boolean>("on") == true
                        runOnUiThread {
                            if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun query(video: Boolean): List<Map<String, Any?>> {
        val uri = if (video) MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val q = Build.VERSION.SDK_INT >= 29
        val folderCol = if (q) "relative_path" else "_data"
        val cols = if (video) arrayOf("_id", "title", "duration", "date_added", "_size", folderCol)
        else arrayOf("_id", "title", "artist", "album", "duration", "date_added", "_size", folderCol)
        val sel = if (video) null
        else "duration>=30000 AND is_ringtone=0 AND is_notification=0 AND is_alarm=0"
        val out = ArrayList<Map<String, Any?>>()
        contentResolver.query(uri, cols, sel, null, null)?.use { c ->
            while (c.moveToNext()) {
                val m = HashMap<String, Any?>()
                m["id"] = c.getLong(0)
                m["title"] = c.getString(1) ?: ""
                val fi = if (video) 5 else 7
                val raw = c.getString(fi) ?: ""
                m["folder"] = if (q) raw else raw.substringBeforeLast('/', "")
                if (video) {
                    m["duration"] = c.getLong(2)
                    m["added"] = c.getLong(3)
                    m["size"] = c.getLong(4)
                } else {
                    m["artist"] = c.getString(2) ?: ""
                    m["album"] = c.getString(3) ?: ""
                    m["duration"] = c.getLong(4)
                    m["added"] = c.getLong(5)
                    m["size"] = c.getLong(6)
                }
                out.add(m)
            }
        }
        return out
    }
}
