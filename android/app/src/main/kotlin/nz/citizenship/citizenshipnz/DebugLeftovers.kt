package nz.citizenship.citizenshipnz

import android.content.Context
import android.content.pm.ApplicationInfo
import java.io.File

/**
 * A debug build unpacks a copy of the Dart code (about 70 MB) into the app's `app_flutter` folder. Installing a
 * release build over it keeps the data folder, so that copy stays behind although nothing reads it. A release build
 * removes exactly those generated files and nothing else; the person's data lives elsewhere (shared_prefs, files).
 */
object DebugLeftovers {
    private val ASSETS = listOf("kernel_blob.bin", "isolate_snapshot_data", "vm_snapshot_data")

    fun removeIfRelease(context: Context) {
        if (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0) return
        val folder = context.getDir("flutter", Context.MODE_PRIVATE)
        Thread { remove(folder) }.start()
    }

    /** [folder] is `app_flutter`. Only the named files are deleted; a directory goes only once it is empty. */
    fun remove(folder: File) {
        val assets = File(folder, "flutter_assets")
        ASSETS.forEach { File(assets, it).delete() }
        assets.delete() // fails, harmlessly, if anything else is in it
        folder.listFiles()?.filter { it.isFile && it.name.startsWith("res_timestamp-") }?.forEach { it.delete() }
    }
}
