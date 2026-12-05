package com.healthos.healthos

import android.app.Activity
import android.os.Build
import android.os.Bundle
import android.widget.TextView
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "nourframe/health")
        if (Build.VERSION.SDK_INT >= 28) HealthBridge(this, channel)
        else
            channel.setMethodCallHandler { call, result ->
                if (call.method == "status") result.success("unavailable")
                else
                    result.error("unavailable", "Health Connect requires Android 9 or newer.", null)
            }
    }
}

class HealthPrivacyActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(
            TextView(this).apply {
                textSize = 18f
                setPadding(42, 64, 42, 42)
                text =
                    "NourFrame health data\n\nYou choose which categories NourFrame reads. Your last 28 days are imported on this phone for activity, sleep, recovery and progress.\n\nYou can separately enable daily summary sync to your own NourFrame server. Device health data is excluded from assistant tools.\n\nOpen Health in NourFrame to export or delete imported copies. Use Health Connect settings to revoke access. NourFrame never writes to Health Connect."
            }
        )
    }
}
