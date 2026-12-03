package nz.citizenship.citizenshipnz

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import nz.citizenship.citizenshipnz.widget.WidgetRenderer
import nz.citizenship.citizenshipnz.widget.WidgetStore

class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_ROUTE = "cnz_route"
        private const val CHANNEL = "nz.citizenship/widget"
    }

    private val avatarPicker by lazy { AvatarPicker(this) }

    @Deprecated("FlutterActivity has no activity-result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!avatarPicker.onActivityResult(requestCode, resultCode, data)) super.onActivityResult(requestCode, resultCode, data)
    }

    /** Screen requested by a tapped home screen widget; handed to Flutter once, then cleared. */
    private var pendingRoute: String? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        DebugLeftovers.removeIfRelease(applicationContext)
        pendingRoute = intent?.getStringExtra(EXTRA_ROUTE)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra(EXTRA_ROUTE)?.let { pendingRoute = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AvatarPicker.CHANNEL).setMethodCallHandler(avatarPicker)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                // The Flutter app pushes the snapshot it calculated; cache it and redraw every widget.
                "update" -> {
                    val json = call.arguments as? String
                    if (json == null) {
                        result.error("bad_args", "expected a JSON string", null)
                    } else {
                        WidgetStore.save(applicationContext, json)
                        WidgetRenderer.updateAll(applicationContext)
                        result.success(null)
                    }
                }
                "consumeLaunchRoute" -> {
                    val r = pendingRoute
                    pendingRoute = null
                    result.success(r)
                }
                else -> result.notImplemented()
            }
        }
    }
}
