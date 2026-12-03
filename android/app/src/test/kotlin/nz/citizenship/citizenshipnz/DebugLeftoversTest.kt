package nz.citizenship.citizenshipnz

import java.io.File
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class DebugLeftoversTest {
    @get:Rule val tmp = TemporaryFolder()

    private fun file(root: File, path: String) = File(root, path).apply { parentFile!!.mkdirs(); writeText("x") }

    @Test
    fun removesOnlyTheGeneratedDebugCopies() {
        val root = tmp.newFolder("app_flutter")
        val gone = listOf("flutter_assets/kernel_blob.bin", "flutter_assets/isolate_snapshot_data", "flutter_assets/vm_snapshot_data", "res_timestamp-1-2")
            .map { file(root, it) }
        val kept = listOf(file(root, "notes.json"), file(root, "flutter_assets/something_else"))
        DebugLeftovers.remove(root)
        gone.forEach { assertFalse(it.path, it.exists()) }
        kept.forEach { assertTrue(it.path, it.exists()) }
    }

    @Test
    fun doesNothingWhenThereIsNothingToRemove() {
        val root = tmp.newFolder("empty")
        DebugLeftovers.remove(root)
        assertTrue(root.exists())
    }
}
