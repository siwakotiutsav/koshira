package com.auraday.auraday

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.AppOpsManager
import android.app.NotificationManager
import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.provider.CalendarContract
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.provider.Settings
import android.speech.RecognizerIntent
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    private val oauthChannelName = "com.auraday/oauth_callback"
    private val deviceChannelName = "com.koshira.app/device"
    private val osOverlayChannelName = "com.koshira.app/os_overlay"
    private val micStreamChannelName = "com.koshira.app/mic_stream"
    private val widgetsChannelName = "com.koshira.app/widgets"
    private val deviceCalendarChannelName = "com.koshira.app/device_calendar"
    private var oauthChannel: MethodChannel? = null
    private var deviceChannel: MethodChannel? = null
    private var osOverlayChannel: MethodChannel? = null
    private var widgetsChannel: MethodChannel? = null
    private var deviceCalendarChannel: MethodChannel? = null
    private var pendingDeepAction: String? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingCalendarPermissionResult: MethodChannel.Result? = null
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
        private const val REQ_CALENDAR_PERMISSION = 4103

        @Volatile
        private var activeInstance: MainActivity? = null

        fun deliverWidgetActionToFlutter(actionType: String, value: String) {
            val inst = activeInstance ?: return
            inst.mainHandler.post {
                try {
                    inst.widgetsChannel?.invokeMethod(
                        "onWidgetAction",
                        mapOf("type" to actionType, "value" to value)
                    )
                } catch (_: Exception) {
                }
            }
        }

        fun deliverWakePhraseUtterance(utterance: String) {
            val inst = activeInstance ?: return
            inst.mainHandler.post {
                try {
                    inst.deviceChannel?.invokeMethod("onWakeWordUtterance", utterance)
                } catch (_: Exception) {
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        activeInstance = this
        oauthChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            oauthChannelName
        )
        intent?.dataString?.let { deliverOAuthCallback(it) }
        intent?.getStringExtra(KoshiraWidgetSync.EXTRA_WIDGET_DEEP_ACTION)?.let {
            pendingDeepAction = it
        }

        deviceChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            deviceChannelName
        )
        deviceChannel?.setMethodCallHandler { call, result ->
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
                "getDeviceHardwareInfo" -> {
                    val socMfg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        Build.SOC_MANUFACTURER ?: ""
                    } else {
                        ""
                    }
                    val socModel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        Build.SOC_MODEL ?: ""
                    } else {
                        ""
                    }
                    result.success(
                        mapOf(
                            "manufacturer" to (Build.MANUFACTURER ?: ""),
                            "brand" to (Build.BRAND ?: ""),
                            "model" to (Build.MODEL ?: ""),
                            "hardware" to (Build.HARDWARE ?: ""),
                            "socManufacturer" to socMfg,
                            "socModel" to socModel,
                            "abis" to Build.SUPPORTED_ABIS.toList()
                        )
                    )
                }
                "isDeviceSilentOrDnd" -> {
                    result.success(isDeviceSilentOrDnd())
                }
                "isIgnoringBatteryOptimizations" -> {
                    result.success(isIgnoringBatteryOptimizations())
                }
                "requestIgnoreBatteryOptimizations" -> {
                    requestIgnoreBatteryOptimizations()
                    result.success(isIgnoringBatteryOptimizations())
                }
                "canRequestPackageInstalls" -> {
                    result.success(canRequestPackageInstalls())
                }
                "requestInstallPackagesPermission" -> {
                    openInstallUnknownAppsSettings()
                    result.success(canRequestPackageInstalls())
                }
                "getDeviceAbis" -> {
                    result.success(Build.SUPPORTED_ABIS.toList())
                }
                "installApk" -> {
                    val apkPath = call.argument<String>("path") ?: ""
                    result.success(handleInstallApk(apkPath))
                }
                "startWakeWordService" -> {
                    val phrase = call.argument<String>("wakePhrase") ?: "Hey Koshira"
                    val ok = handleStartWakeWordService(phrase)
                    result.success(ok)
                }
                "stopWakeWordService" -> {
                    handleStopWakeWordService()
                    result.success(true)
                }
                "isWakeWordServiceRunning" -> {
                    result.success(KoshiraWakeWordService.isRunning)
                }
                else -> result.notImplemented()
            }
        }

        widgetsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            widgetsChannelName
        )
        widgetsChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "syncWidgetState" -> {
                    @Suppress("UNCHECKED_CAST")
                    val payload = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                    KoshiraWidgetSync.saveAndRefreshAll(this, payload)
                    result.success(true)
                }
                "consumePendingWidgetActions" -> {
                    result.success(KoshiraWidgetSync.consumePendingActions(this))
                }
                "consumeInitialDeepAction" -> {
                    val act = pendingDeepAction
                    pendingDeepAction = null
                    result.success(act)
                }
                else -> result.notImplemented()
            }
        }

        deviceCalendarChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            deviceCalendarChannelName
        )
        deviceCalendarChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(hasCalendarPermission())
                "requestPermission" -> handleRequestCalendarPermission(result)
                "listCalendars" -> result.success(handleListDeviceCalendars())
                "listEvents" -> {
                    val calIds = call.argument<List<String>>("calendarIds") ?: emptyList()
                    val startMs = (call.argument<Number>("startMs"))?.toLong()
                        ?: (System.currentTimeMillis() - 7L * 86400_000L)
                    val endMs = (call.argument<Number>("endMs"))?.toLong()
                        ?: (System.currentTimeMillis() + 60L * 86400_000L)
                    result.success(handleListDeviceCalendarEvents(calIds, startMs, endMs))
                }
                else -> result.notImplemented()
            }
        }

        osOverlayChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            osOverlayChannelName
        )
        osOverlayChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "hasOverlayPermission" -> {
                    result.success(hasOverlayPermission())
                }
                "requestOverlayPermission" -> {
                    if (!hasOverlayPermission() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        } catch (_: Exception) {
                            openAppInfoDetails()
                        }
                    }
                    result.success(hasOverlayPermission())
                }
                "openAppInfoSettings" -> {
                    openAppInfoDetails()
                    result.success(true)
                }
                "hasDetoxAccessPermission" -> {
                    result.success(hasDetoxAccessPermission())
                }
                "isDeviceAdminActive" -> {
                    result.success(isDeviceAdminActive())
                }
                "requestDeviceAdmin" -> {
                    try {
                        val comp = ComponentName(this, KoshiraDeviceAdminReceiver::class.java)
                        val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                            putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, comp)
                            putExtra(
                                DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                                "Prevents Koshira from being uninstalled while a scheduled Hard Lock session is active."
                            )
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                    } catch (_: Exception) {
                        openAppInfoDetails()
                    }
                    result.success(isDeviceAdminActive())
                }
                "requestUsageStatsPermission" -> {
                    try {
                        startActivity(
                            Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        )
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                "requestAccessibilityPermission" -> {
                    try {
                        startActivity(
                            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                        )
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                "showFloatingTimer", "updateFloatingTimer" -> {
                    // Only start the foreground overlay service once SYSTEM_ALERT_WINDOW is confirmed granted!
                    if (!hasOverlayPermission()) {
                        result.success(false)
                        return@setMethodCallHandler
                    }
                    val timeText = call.argument<String>("timeText") ?: "25:00"
                    val label = call.argument<String>("label") ?: "Research Mode"
                    val svc = Intent(this, KoshiraOverlayService::class.java).apply {
                        action = if (call.method == "showFloatingTimer") {
                            KoshiraOverlayService.ACTION_SHOW_TIMER
                        } else {
                            KoshiraOverlayService.ACTION_UPDATE_TIMER
                        }
                        putExtra(KoshiraOverlayService.EXTRA_TIME_TEXT, timeText)
                        putExtra(KoshiraOverlayService.EXTRA_LABEL, label)
                    }
                    try {
                        ContextCompat.startForegroundService(this, svc)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "hideFloatingTimer" -> {
                    val svc = Intent(this, KoshiraOverlayService::class.java).apply {
                        action = KoshiraOverlayService.ACTION_HIDE_TIMER
                    }
                    try {
                        startService(svc)
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                "syncDetoxNativeConfig" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    val allowlistMode = call.argument<Boolean>("allowlistMode") ?: true
                    val allowedApps = call.argument<List<String>>("allowedApps") ?: emptyList()
                    val blocked = call.argument<List<String>>("blockedTokens") ?: emptyList()
                    val hardLockActive = call.argument<Boolean>("hardLockActive") ?: false
                    val goal = call.argument<String>("goal") ?: "Stay focused on your goal."
                    getSharedPreferences(
                        KoshiraDetoxAccessibilityService.PREFS_NAME,
                        Context.MODE_PRIVATE
                    ).edit()
                        .putBoolean(KoshiraDetoxAccessibilityService.KEY_ACTIVE, active)
                        .putBoolean(KoshiraDetoxAccessibilityService.KEY_ALLOWLIST_MODE, allowlistMode)
                        .putStringSet(
                            KoshiraDetoxAccessibilityService.KEY_ALLOWED_APPS,
                            allowedApps.toSet()
                        )
                        .putStringSet(
                            KoshiraDetoxAccessibilityService.KEY_BLOCKED_TOKENS,
                            blocked.toSet()
                        )
                        .putBoolean(KoshiraDetoxAccessibilityService.KEY_HARD_LOCK_ACTIVE, hardLockActive)
                        .putString(KoshiraDetoxAccessibilityService.KEY_GOAL, goal)
                        .apply()

                    val svc = Intent(this, KoshiraOverlayService::class.java).apply {
                        action = if (active) {
                            KoshiraOverlayService.ACTION_START_DETOX_WATCH
                        } else {
                            KoshiraOverlayService.ACTION_STOP_DETOX_WATCH
                        }
                    }
                    try {
                        if (active) {
                            ContextCompat.startForegroundService(this, svc)
                        } else {
                            startService(svc)
                        }
                    } catch (_: Exception) {
                    }
                    result.success(true)
                }
                "showDetoxCountdownAndKill" -> {
                    val target = call.argument<String>("targetName") ?: "Blocked App"
                    val msg = call.argument<String>("message")
                        ?: "Stay focused. Your future self will thank you."
                    val sec = call.argument<Int>("countdownSeconds") ?: 5
                    val svc = Intent(this, KoshiraOverlayService::class.java).apply {
                        action = KoshiraOverlayService.ACTION_SHOW_DETOX
                        putExtra(KoshiraOverlayService.EXTRA_TARGET, target)
                        putExtra(KoshiraOverlayService.EXTRA_MESSAGE, msg)
                        putExtra(KoshiraOverlayService.EXTRA_COUNTDOWN, sec)
                    }
                    try {
                        ContextCompat.startForegroundService(this, svc)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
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
        } else if (requestCode == REQ_CALENDAR_PERMISSION) {
            pendingCalendarPermissionResult?.success(hasCalendarPermission())
            pendingCalendarPermissionResult = null
        }
    }

    private fun hasCalendarPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CALENDAR
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun handleRequestCalendarPermission(result: MethodChannel.Result) {
        if (hasCalendarPermission()) {
            result.success(true)
            return
        }
        pendingCalendarPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(
                Manifest.permission.READ_CALENDAR,
                Manifest.permission.WRITE_CALENDAR
            ),
            REQ_CALENDAR_PERMISSION
        )
    }

    private fun handleListDeviceCalendars(): List<Map<String, Any>> {
        if (!hasCalendarPermission()) return emptyList()
        val list = mutableListOf<Map<String, Any>>()
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.CALENDAR_COLOR,
            CalendarContract.Calendars.IS_PRIMARY
        )
        try {
            contentResolver.query(
                CalendarContract.Calendars.CONTENT_URI,
                projection,
                "${CalendarContract.Calendars.VISIBLE} = 1",
                null,
                "${CalendarContract.Calendars.IS_PRIMARY} DESC, ${CalendarContract.Calendars.CALENDAR_DISPLAY_NAME} ASC"
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    val id = cursor.getLong(0).toString()
                    val name = cursor.getString(1) ?: "Calendar"
                    val accountName = cursor.getString(2) ?: ""
                    val accountType = cursor.getString(3) ?: ""
                    val color = cursor.getInt(4)
                    val isPrimary = cursor.getInt(5) == 1
                    list.add(
                        mapOf(
                            "id" to id,
                            "name" to name,
                            "accountName" to accountName,
                            "accountType" to accountType,
                            "color" to color,
                            "isPrimary" to isPrimary
                        )
                    )
                }
            }
        } catch (_: Exception) {
        }
        return list
    }

    private fun handleListDeviceCalendarEvents(
        calendarIds: List<String>,
        startMs: Long,
        endMs: Long
    ): List<Map<String, Any>> {
        if (!hasCalendarPermission()) return emptyList()
        val allowedIds = calendarIds.toSet()
        val list = mutableListOf<Map<String, Any>>()
        val builder = CalendarContract.Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(builder, startMs)
        ContentUris.appendId(builder, endMs)
        val projection = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.CALENDAR_ID,
            CalendarContract.Instances.CALENDAR_DISPLAY_NAME,
            CalendarContract.Instances.ACCOUNT_TYPE,
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.DESCRIPTION,
            CalendarContract.Instances.EVENT_LOCATION,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY
        )
        try {
            contentResolver.query(
                builder.build(),
                projection,
                null,
                null,
                "${CalendarContract.Instances.BEGIN} ASC"
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    val eventId = cursor.getLong(0).toString()
                    val calId = cursor.getLong(1).toString()
                    if (allowedIds.isNotEmpty() && !allowedIds.contains(calId)) {
                        continue
                    }
                    val calName = cursor.getString(2) ?: "Device Calendar"
                    val accountType = cursor.getString(3) ?: ""
                    val title = cursor.getString(4)?.trim().orEmpty()
                    if (title.isEmpty()) continue
                    val description = cursor.getString(5)?.trim().orEmpty()
                    val location = cursor.getString(6)?.trim().orEmpty()
                    val beginMs = cursor.getLong(7)
                    val finishMs = cursor.getLong(8).coerceAtLeast(beginMs + 1800_000L)
                    val allDay = cursor.getInt(9) == 1
                    list.add(
                        mapOf(
                            "id" to "${calId}_${eventId}_$beginMs",
                            "calendarId" to calId,
                            "calendarName" to calName,
                            "accountType" to accountType,
                            "title" to title,
                            "description" to description,
                            "location" to location,
                            "startMs" to beginMs,
                            "endMs" to finishMs,
                            "allDay" to allDay
                        )
                    )
                    if (list.size >= 400) break
                }
            }
        } catch (_: Exception) {
        }
        return list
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

    override fun onResume() {
        super.onResume()
        activeInstance = this
        // Re-check overlay, Detox access, Device Admin, Install Unknown Apps, and
        // Battery Optimization permissions whenever returning from Android Settings.
        mainHandler.post {
            try {
                osOverlayChannel?.invokeMethod(
                    "onPermissionsChanged",
                    mapOf(
                        "overlay" to hasOverlayPermission(),
                        "detoxAccess" to hasDetoxAccessPermission(),
                        "deviceAdmin" to isDeviceAdminActive(),
                        "installPackages" to canRequestPackageInstalls(),
                        "batteryUnrestricted" to isIgnoringBatteryOptimizations()
                    )
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun isDeviceSilentOrDnd(): Boolean {
        return try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val silentOrVibrate = am.ringerMode != AudioManager.RINGER_MODE_NORMAL
            val dnd = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL &&
                    nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
            } else {
                false
            }
            silentOrVibrate || dnd
        } catch (_: Exception) {
            false
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(packageName)
        } catch (_: Exception) {
            false
        }
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val intent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                )
            } catch (_: Exception) {
                openAppInfoDetails()
            }
        }
    }

    private fun canRequestPackageInstalls(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        return try {
            packageManager.canRequestPackageInstalls()
        } catch (_: Exception) {
            false
        }
    }

    private fun openInstallUnknownAppsSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
        } catch (_: Exception) {
            openAppInfoDetails()
        }
    }

    private fun handleInstallApk(apkPath: String): Map<String, Any> {
        if (apkPath.isBlank()) {
            return mapOf("ok" to false, "error" to "Downloaded APK path is empty.")
        }
        val file = File(apkPath)
        if (!file.exists() || !file.isFile) {
            return mapOf("ok" to false, "error" to "APK file not found at $apkPath")
        }
        if (file.length() < 1_000_000L) {
            return mapOf(
                "ok" to false,
                "error" to "Downloaded APK appears incomplete (${file.length()} bytes)."
            )
        }
        if (!canRequestPackageInstalls()) {
            return mapOf(
                "ok" to false,
                "needsPermission" to true,
                "error" to "Please allow \"Install unknown apps\" for Koshira in Android Settings first."
            )
        }
        return try {
            val contentUri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                file
            )
            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(contentUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(installIntent)
            mapOf("ok" to true, "uri" to contentUri.toString())
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "error" to "Android installer failed to launch: ${e.message ?: e.javaClass.simpleName}"
            )
        }
    }

    private fun handleStartWakeWordService(wakePhrase: String): Boolean {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val svc = Intent(this, KoshiraWakeWordService::class.java).apply {
            action = KoshiraWakeWordService.ACTION_START
            putExtra(KoshiraWakeWordService.EXTRA_WAKE_PHRASE, wakePhrase)
        }
        return try {
            ContextCompat.startForegroundService(this, svc)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun handleStopWakeWordService() {
        val svc = Intent(this, KoshiraWakeWordService::class.java).apply {
            action = KoshiraWakeWordService.ACTION_STOP
        }
        try {
            startService(svc)
        } catch (_: Exception) {
        }
    }

    private fun hasOverlayPermission(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            Settings.canDrawOverlays(this)
    }

    private fun hasDetoxAccessPermission(): Boolean {
        val accOn = KoshiraDetoxAccessibilityService.instance != null
        val usageOn = hasUsageStatsPermission()
        return accOn || usageOn
    }

    private fun isDeviceAdminActive(): Boolean {
        return try {
            val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
            val comp = ComponentName(this, KoshiraDeviceAdminReceiver::class.java)
            dpm.isAdminActive(comp)
        } catch (_: Exception) {
            false
        }
    }

    private fun openAppInfoDetails() {
        try {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
        } catch (_: Exception) {
        }
    }

    private fun hasUsageStatsPermission(): Boolean {
        return try {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    packageName
                )
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) {
            false
        }
    }

    override fun onDestroy() {
        if (activeInstance === this) {
            activeInstance = null
        }
        stopMicCapture()
        stopActivePlayer(completed = false)
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        intent.dataString?.let { deliverOAuthCallback(it) }
        intent.getStringExtra(KoshiraWidgetSync.EXTRA_WIDGET_DEEP_ACTION)?.let { action ->
            widgetsChannel?.invokeMethod("onWidgetDeepAction", action)
        }
    }

    private fun deliverOAuthCallback(uriString: String) {
        if (uriString.startsWith("com.googleusercontent.apps.") ||
            uriString.startsWith("com.auraday.app:")
        ) {
            oauthChannel?.invokeMethod("onOAuthRedirect", uriString)
        }
    }
}
