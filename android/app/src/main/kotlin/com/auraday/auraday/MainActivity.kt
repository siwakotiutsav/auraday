package com.auraday.auraday

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.speech.RecognizerIntent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.auraday/oauth_callback"
    private val deviceChannelName = "com.koshira.app/device"
    private var oauthChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private var activePlayer: MediaPlayer? = null
    private var pendingPlayResult: MethodChannel.Result? = null

    companion object {
        private const val REQ_VOICE_PERMISSIONS = 4101
        private const val REQ_SPEECH_CAPTURE = 4102
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            oauthChannelName
        )
        intent?.dataString?.let { deliverOAuthCallback(it) }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            deviceChannelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestVoicePermissions" -> handleRequestVoicePermissions(result)
                "startSpeechCapture" -> {
                    val prompt = call.argument<String>("prompt") ?: "Listening for Koshira..."
                    handleStartSpeechCapture(prompt, result)
                }
                "getInstalledApps" -> handleGetInstalledApps(result)
                "getAppCacheDir" -> result.success(cacheDir.absolutePath)
                "playWavFile" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrEmpty()) {
                        result.success(false)
                    } else {
                        handlePlayWavFile(path, result)
                    }
                }
                "stopWavFile" -> {
                    stopActivePlayer(completed = false)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun stopActivePlayer(completed: Boolean) {
        try {
            activePlayer?.let { mp ->
                if (mp.isPlaying) {
                    mp.stop()
                }
                mp.release()
            }
        } catch (_: Exception) {
        } finally {
            activePlayer = null
        }
        pendingPlayResult?.let { pending ->
            pendingPlayResult = null
            try {
                pending.success(completed)
            } catch (_: Exception) {
            }
        }
    }

    private fun handlePlayWavFile(path: String, result: MethodChannel.Result) {
        stopActivePlayer(completed = false)
        try {
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                setDataSource(path)
                setOnCompletionListener {
                    stopActivePlayer(completed = true)
                }
                setOnErrorListener { _, _, _ ->
                    stopActivePlayer(completed = false)
                    true
                }
                prepare()
                start()
            }
            activePlayer = mp
            pendingPlayResult = result
        } catch (_: Exception) {
            stopActivePlayer(completed = false)
            result.success(false)
        }
    }

    private fun handleRequestVoicePermissions(result: MethodChannel.Result) {
        val needed = mutableListOf<String>()
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            needed.add(Manifest.permission.RECORD_AUDIO)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS)
            != PackageManager.PERMISSION_GRANTED
        ) {
            needed.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (needed.isEmpty()) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, needed.toTypedArray(), REQ_VOICE_PERMISSIONS)
    }

    private fun handleStartSpeechCapture(prompt: String, result: MethodChannel.Result) {
        try {
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
            }
            pendingSpeechResult = result
            startActivityForResult(intent, REQ_SPEECH_CAPTURE)
        } catch (_: Exception) {
            pendingSpeechResult = null
            result.success(null)
        }
    }

    private fun handleGetInstalledApps(result: MethodChannel.Result) {
        try {
            val pm = packageManager
            val mainIntent = Intent(Intent.ACTION_MAIN, null).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
            }
            val apps = pm.queryIntentActivities(mainIntent, 0)
            val list = mutableListOf<Map<String, String>>()
            val seen = mutableSetOf<String>()
            for (resolveInfo in apps) {
                val pkg = resolveInfo.activityInfo?.packageName ?: continue
                if (pkg == packageName || seen.contains(pkg)) continue
                seen.add(pkg)
                val label = resolveInfo.loadLabel(pm)?.toString()?.trim() ?: pkg
                if (label.isNotEmpty()) {
                    list.add(mapOf("name" to label, "package" to pkg))
                }
            }
            list.sortBy { it["name"]?.lowercase(Locale.getDefault()) }
            result.success(list)
        } catch (_: Exception) {
            result.success(emptyList<Map<String, String>>())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_VOICE_PERMISSIONS) {
            val micGranted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.RECORD_AUDIO
            ) == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(micGranted)
            pendingPermissionResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_SPEECH_CAPTURE) {
            val spoken = if (resultCode == Activity.RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else {
                null
            }
            pendingSpeechResult?.success(spoken)
            pendingSpeechResult = null
        }
    }

    override fun onDestroy() {
        stopActivePlayer(completed = false)
        super.onDestroy()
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
