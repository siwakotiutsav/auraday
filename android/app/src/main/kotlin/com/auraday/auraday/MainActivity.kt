package com.auraday.auraday

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.RecognizerIntent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.auraday/oauth_callback"
    private val deviceChannelName = "com.koshira.app/device"
    private val micStreamChannelName = "com.koshira.app/mic_stream"
    private var oauthChannel: MethodChannel? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private var activePlayer: MediaPlayer? = null
    private var pendingPlayResult: MethodChannel.Result? = null
    private val micRunning = AtomicBoolean(false)
    private var micThread: Thread? = null
    private var audioRecord: AudioRecord? = null
    private var echoCanceler: AcousticEchoCanceler? = null
    private val mainHandler = Handler(Looper.getMainLooper())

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
                "hasMicrophonePermission" -> {
                    val granted = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED
                    result.success(granted)
                }
                "startWakeWordForegroundService" -> {
                    val phrase = call.argument<String>("wakePhrase") ?: "Hey Koshira"
                    val hasMic = ContextCompat.checkSelfPermission(
                        this,
                        Manifest.permission.RECORD_AUDIO
                    ) == PackageManager.PERMISSION_GRANTED
                    if (!hasMic) {
                        result.success(false)
                    } else {
                        try {
                            val svc = Intent(this, KoshiraWakeWordService::class.java).apply {
                                putExtra(KoshiraWakeWordService.EXTRA_WAKE_PHRASE, phrase)
                            }
                            ContextCompat.startForegroundService(this, svc)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "stopWakeWordForegroundService" -> {
                    try {
                        stopService(Intent(this, KoshiraWakeWordService::class.java))
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            micStreamChannelName
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                if (events != null) {
                    startMicCapture(events)
                }
            }

            override fun onCancel(arguments: Any?) {
                stopMicCapture()
            }
        })
    }

    private fun startMicCapture(events: EventChannel.EventSink) {
        stopMicCapture()
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            mainHandler.post {
                events.error("PERMISSION_DENIED", "Microphone permission not granted", null)
            }
            return
        }

        val sampleRate = 16000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        ).coerceAtLeast(3200)

        try {
            val rec = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minBuf * 2
            )
            if (rec.state != AudioRecord.STATE_INITIALIZED) {
                rec.release()
                mainHandler.post {
                    events.error("MIC_INIT_FAILED", "AudioRecord failed to initialize", null)
                }
                return
            }

            if (AcousticEchoCanceler.isAvailable()) {
                try {
                    echoCanceler = AcousticEchoCanceler.create(rec.audioSessionId)?.apply {
                        enabled = true
                    }
                } catch (_: Exception) {
                }
            }

            audioRecord = rec
            micRunning.set(true)
            rec.startRecording()

            micThread = Thread {
                val frameBytes = 3200 // 100ms at 16kHz 16-bit mono
                val buf = ByteArray(frameBytes)
                while (micRunning.get()) {
                    val read = try {
                        rec.read(buf, 0, buf.size)
                    } catch (_: Exception) {
                        -1
                    }
                    if (read > 0) {
                        val copy = buf.copyOf(read)
                        mainHandler.post {
                            if (micRunning.get()) {
                                events.success(copy)
                            }
                        }
                    } else if (read < 0) {
                        break
                    }
                }
            }.apply {
                name = "KoshiraMicCapture"
                start()
            }
        } catch (e: Exception) {
            stopMicCapture()
            mainHandler.post {
                events.error("MIC_ERROR", e.message ?: "Microphone capture failed", null)
            }
        }
    }

    private fun stopMicCapture() {
        micRunning.set(false)
        try {
            audioRecord?.stop()
        } catch (_: Exception) {
        }
        try {
            echoCanceler?.release()
        } catch (_: Exception) {
        }
        echoCanceler = null
        try {
            audioRecord?.release()
        } catch (_: Exception) {
        }
        audioRecord = null
        try {
            micThread?.join(250)
        } catch (_: Exception) {
        }
        micThread = null
    }

    override fun onDestroy() {
        stopMicCapture()
        stopActivePlayer(completed = false)
        super.onDestroy()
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
