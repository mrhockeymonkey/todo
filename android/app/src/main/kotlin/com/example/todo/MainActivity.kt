package io.github.mrhockeymonkey.todo

import android.content.ComponentName
import android.content.Intent
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val background = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "todo/app_usage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> result.success(
                        mapOf(
                            "usageAccess" to UsageReader.hasAccess(this),
                            "accessibility" to isPopupServiceEnabled(),
                        ),
                    )

                    "getTodayUsage" -> {
                        val packages = call.argument<List<String>>("packages").orEmpty()
                        background.execute {
                            val outcome = runCatching {
                                UsageReader.today(this, packages).mapValues { it.value.durationMs }
                            }
                            runOnUiThread {
                                outcome.fold(
                                    { result.success(it) },
                                    { result.error("usage_failed", it.message, null) },
                                )
                            }
                        }
                    }

                    "openUsageAccessSettings" -> {
                        startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                        result.success(null)
                    }

                    "openAccessibilitySettings" -> {
                        startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        background.shutdown()
        super.onDestroy()
    }

    private fun isPopupServiceEnabled(): Boolean {
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
        val service = ComponentName(this, TikTokPopupService::class.java)
        return enabled.orEmpty().split(':').any { ComponentName.unflattenFromString(it) == service }
    }
}
