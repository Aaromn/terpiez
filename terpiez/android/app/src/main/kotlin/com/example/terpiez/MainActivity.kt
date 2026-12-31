package com.example.terpiez

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureOpenFinderRequest(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        captureOpenFinderRequest(intent)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "terpiez/proximity_service"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val locations = call.argument<String>("locations") ?: "[]"
                    ProximityLocationService.start(this, locations)
                    result.success(true)
                }
                "stop" -> {
                    ProximityLocationService.stop(this)
                    result.success(true)
                }
                "consumeOpenFinderRequest" -> {
                    result.success(consumeOpenFinderRequest())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun captureOpenFinderRequest(intent: Intent?) {
        if (intent?.getBooleanExtra(EXTRA_OPEN_FINDER, false) == true) {
            shouldOpenFinder = true
            intent.removeExtra(EXTRA_OPEN_FINDER)
        }
    }

    private fun consumeOpenFinderRequest(): Boolean {
        val result = shouldOpenFinder
        shouldOpenFinder = false
        return result
    }

    companion object {
        const val EXTRA_OPEN_FINDER = "open_finder"
        private var shouldOpenFinder = false
    }
}
