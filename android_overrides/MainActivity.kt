package com.ayoub.ayoub_player

import android.content.ContentUris
import android.graphics.Bitmap
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private val pool = Executors.newFixedThreadPool(3)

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
        val cols = if (video) arrayOf("_id", "title", "duration", "date_added", "_size")
        else arrayOf("_id", "title", "artist", "album", "duration", "date_added", "_size")
        val sel = if (video) null
        else "duration>=30000 AND is_ringtone=0 AND is_notification=0 AND is_alarm=0"
        val out = ArrayList<Map<String, Any?>>()
        contentResolver.query(uri, cols, sel, null, null)?.use { c ->
            while (c.moveToNext()) {
                val m = HashMap<String, Any?>()
                m["id"] = c.getLong(0)
                m["title"] = c.getString(1) ?: ""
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
