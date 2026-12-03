package nz.citizenship.citizenshipnz

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

/**
 * Optional profile picture. The system picker hands back only the image the person chose, so no storage or photo
 * permission is requested. A small (at most 512 px) JPEG copy is kept in the app's private files.
 */
class AvatarPicker(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL = "nz.citizenship/avatar"
        private const val REQUEST = 4207
        private const val SIZE = 512
    }

    private var pending: MethodChannel.Result? = null

    private val folder get() = File(activity.filesDir, "avatar")

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pick" -> {
                if (pending != null) {
                    result.error("busy", "A picker is already open", null)
                    return
                }
                val intent = Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)
                pending = result
                try {
                    activity.startActivityForResult(intent, REQUEST)
                } catch (e: Exception) {
                    pending = null
                    result.error("no_picker", "No app can choose a photo", null)
                }
            }
            // Removes every stored picture except [keep] (a file name), so old copies never pile up.
            "prune" -> {
                val keep = call.arguments as? String
                folder.listFiles()?.forEach { if (it.name != keep) it.delete() }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Returns true when the result belonged to the picker. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val result = pending ?: return true
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null) // cancelled
            return true
        }
        Thread {
            val path = try {
                store(uri)
            } catch (e: Exception) {
                null
            } catch (e: OutOfMemoryError) {
                null
            }
            activity.runOnUiThread {
                if (path == null) result.error("unreadable", "That image could not be read", null) else result.success(path)
            }
        }.start()
        return true
    }

    private fun store(uri: Uri): String? {
        val resolver = activity.contentResolver
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) } ?: Unit
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (minOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= SIZE) sample *= 2
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, options) } ?: return null

        var degrees = 0
        if (Build.VERSION.SDK_INT >= 24) {
            resolver.openInputStream(uri)?.use {
                degrees = when (ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1)) {
                    ExifInterface.ORIENTATION_ROTATE_90 -> 90
                    ExifInterface.ORIENTATION_ROTATE_180 -> 180
                    ExifInterface.ORIENTATION_ROTATE_270 -> 270
                    else -> 0
                }
            }
        }
        // centre square, rotated upright, scaled down to SIZE
        val side = minOf(decoded.width, decoded.height)
        val scale = minOf(1f, SIZE.toFloat() / side)
        val matrix = Matrix().apply {
            postScale(scale, scale)
            postRotate(degrees.toFloat())
        }
        val square = Bitmap.createBitmap(decoded, (decoded.width - side) / 2, (decoded.height - side) / 2, side, side, matrix, true)
        folder.mkdirs()
        val file = File(folder, "avatar_${System.currentTimeMillis()}.jpg")
        FileOutputStream(file).use { square.compress(Bitmap.CompressFormat.JPEG, 85, it) }
        return file.absolutePath
    }
}
