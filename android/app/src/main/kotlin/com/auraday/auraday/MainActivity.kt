package com.auraday.auraday

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.auraday/oauth_callback"
    private var oauthChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            oauthChannelName
        )
        intent?.dataString?.let { deliverOAuthCallback(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.dataString?.let { deliverOAuthCallback(it) }
    }

    private fun deliverOAuthCallback(uriString: String) {
        if (uriString.startsWith("com.googleusercontent.apps.") ||
            uriString.startsWith("com.auraday.app:")
        ) {
            oauthChannel?.invokeMethod("onOAuthRedirect", uriString)
        }
    }
}
