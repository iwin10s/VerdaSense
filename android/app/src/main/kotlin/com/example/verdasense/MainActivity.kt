package com.example.verdasense

import android.annotation.TargetApi
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/// "verdasense/photo" (decision AV, lib/screens/upload/gallery_photo.dart):
/// the SDK level, and full-size JPEG re-encoding of gallery photos the
/// analysis Space can't read (HEIC/HEIF, WebP). Android 9+ only.
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "verdasense/photo")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "convertToJpeg" -> {
                        val path = call.argument<String>("path")
                        if (path == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
                            result.error("unsupported", "Needs Android 9 or later", null)
                        } else {
                            worker.execute {
                                try {
                                    val out = toJpeg(File(path))
                                    runOnUiThread { result.success(out.absolutePath) }
                                } catch (t: Throwable) {
                                    // Includes OutOfMemoryError on very large photos.
                                    runOnUiThread { result.error("convert_failed", t.javaClass.simpleName, null) }
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// Full size (no target size), EXIF orientation applied to the pixels by
    /// ImageDecoder, so the JPEG is upright without an orientation tag.
    @TargetApi(Build.VERSION_CODES.P)
    private fun toJpeg(src: File): File {
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(src)) { decoder, _, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
        }
        val out = File(cacheDir, "gallery_${System.currentTimeMillis()}.jpg")
        try {
            FileOutputStream(out).use { stream ->
                if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 100, stream)) {
                    throw IllegalStateException("JPEG encode failed")
                }
            }
        } finally {
            bitmap.recycle()
        }
        return out
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }
}
