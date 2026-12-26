package com.example.civic_pulse

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    // The Facebook SDK auto-initializes from the manifest meta-data
    // (com.facebook.sdk.ApplicationId / ClientToken in strings.xml),
    // so no manual FacebookSdk init is needed here. The app module
    // must not reference FacebookSdk directly: the SDK is only a
    // transitive runtime dependency via flutter_facebook_auth, so
    // referencing it here breaks compileDebugKotlin.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "civic_pulse/facebook_config"
        ).setMethodCallHandler { call, result ->
            if (call.method == "getFacebookAppId") {
                result.success(getString(R.string.facebook_app_id))
            } else {
                result.notImplemented()
            }
        }
    }
}
