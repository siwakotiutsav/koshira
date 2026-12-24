package com.auraday.auraday

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.CountDownTimer
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import kotlin.math.abs

/**
 * Foreground service providing true OS-level always-on-top overlays on Android:
 * 1. Draggable Research Mode floating countdown pill (tap to restore Koshira).
 * 2. System-level fullscreen Detox Mode 5-second countdown overlay that redirects
 *    to Home screen (GLOBAL_ACTION_HOME / ACTION_MAIN HOME) when countdown hits 0.
 * 3. Lightweight UsageStatsManager fallback monitor when Detox is active.
 */
class KoshiraOverlayService : Service() {
    companion object {
        const val CHANNEL_ID = "koshira_overlay_channel"
        const val NOTIFICATION_ID = 4502

        const val ACTION_SHOW_TIMER = "com.koshira.app.SHOW_TIMER"
        const val ACTION_UPDATE_TIMER = "com.koshira.app.UPDATE_TIMER"
        const val ACTION_HIDE_TIMER = "com.koshira.app.HIDE_TIMER"
        const val ACTION_SHOW_DETOX = "com.koshira.app.SHOW_DETOX"
        const val ACTION_START_DETOX_WATCH = "com.koshira.app.START_DETOX_WATCH"
        const val ACTION_STOP_DETOX_WATCH = "com.koshira.app.STOP_DETOX_WATCH"

        const val EXTRA_TIME_TEXT = "time_text"
        const val EXTRA_LABEL = "label"
        const val EXTRA_TARGET = "target_name"
        const val EXTRA_MESSAGE = "message"
        const val EXTRA_COUNTDOWN = "countdown"
    }

    private var windowManager: WindowManager? = null
    private var timerView: View? = null
    private var timerTextView: TextView? = null
    private var timerLabelView: TextView? = null
    private var detoxView: View? = null
    private var detoxCountdown: CountDownTimer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var watchingUsageStats = false
    private var lastUsageBlockedPkg = ""
    private var lastUsageTriggerMs = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureForeground("Koshira active session")
        when (intent?.action) {
            ACTION_SHOW_TIMER, ACTION_UPDATE_TIMER -> {
                if (!canDrawOverlays()) {
                    removeTimerBubble()
                    stopIfNothingActive()
                    return START_NOT_STICKY
                }
                val timeText = intent.getStringExtra(EXTRA_TIME_TEXT) ?: "25:00"
                val label = intent.getStringExtra(EXTRA_LABEL) ?: "Research Mode"
                showOrUpdateTimerBubble(timeText, label)
            }
            ACTION_HIDE_TIMER -> {
                removeTimerBubble()
                stopIfNothingActive()
            }
            ACTION_SHOW_DETOX -> {
                val target = intent.getStringExtra(EXTRA_TARGET) ?: "Blocked App"
                val msg = intent.getStringExtra(EXTRA_MESSAGE)
                    ?: "Stay focused. Your future self will thank you."
                val sec = intent.getIntExtra(EXTRA_COUNTDOWN, 5).coerceIn(1, 30)
                showDetoxFullscreenOverlay(target, msg, sec)
            }
            ACTION_START_DETOX_WATCH -> {
                startUsageStatsWatcher()
            }
            ACTION_STOP_DETOX_WATCH -> {
                stopUsageStatsWatcher()
                removeDetoxOverlay()
                stopIfNothingActive()
            }
        }
        return START_STICKY
    }

    private fun ensureForeground(text: String) {
        val notif = buildNotification(text)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    NOTIFICATION_ID,
                    notif,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(NOTIFICATION_ID, notif)
            }
        } catch (_: Exception) {
        }
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(
                CHANNEL_ID,
                "Koshira Focus & Detox Overlay",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps your floating Research timer and Detox blocker active."
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(ch)
        }
    }

    private fun buildNotification(subtitle: String): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPending = PendingIntent.getActivity(
            this, 0, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Koshira")
            .setContentText(subtitle)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setSilent(true)
            .setContentIntent(openPending)
            .build()
    }

    private fun canDrawOverlays(): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
    }

    private fun overlayWindowType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun showOrUpdateTimerBubble(timeText: String, label: String) {
        // Always update the standard ongoing notification with live countdown so
        // Focus/Research Mode degrades gracefully when SYSTEM_ALERT_WINDOW is
        // denied or restricted by Android 13+ / Google Play Protect.
        ensureForeground("$label · $timeText")
        if (!canDrawOverlays()) return
        if (timerView != null) {
            timerTextView?.text = timeText
            timerLabelView?.text = label
            return
        }

        val density = resources.displayMetrics.density
        val padH = (16 * density).toInt()
        val padV = (10 * density).toInt()

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padH, padV, padH, padV)
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#3B0764"))
                cornerRadius = 22 * density
                setStroke((2 * density).toInt(), Color.parseColor("#A855F7"))
            }
            elevation = 12 * density
        }

        val tvTime = TextView(this).apply {
            text = timeText
            setTextColor(Color.WHITE)
            textSize = 18f
            typeface = Typeface.MONOSPACE
            setTypeface(typeface, Typeface.BOLD)
        }
        val tvLabel = TextView(this).apply {
            text = label
            setTextColor(Color.parseColor("#E9D5FF"))
            textSize = 11f
            maxLines = 1
        }
        container.addView(tvTime)
        container.addView(tvLabel)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.END
            x = (16 * density).toInt()
            y = (120 * density).toInt()
        }

        var initialX = 0
        var initialY = 0
        var touchX = 0f
        var touchY = 0f
        var moved = false

        container.setOnTouchListener { _, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = params.x
                    initialY = params.y
                    touchX = event.rawX
                    touchY = event.rawY
                    moved = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (touchX - event.rawX).toInt()
                    val dy = (event.rawY - touchY).toInt()
                    if (abs(dx) > 8 || abs(dy) > 8) moved = true
                    params.x = initialX + dx
                    params.y = initialY + dy
                    try {
                        windowManager?.updateViewLayout(container, params)
                    } catch (_: Exception) {
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!moved) {
                        val restore = Intent(this, MainActivity::class.java).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                        }
                        startActivity(restore)
                    }
                    true
                }
                else -> false
            }
        }

        try {
            windowManager?.addView(container, params)
            timerView = container
            timerTextView = tvTime
            timerLabelView = tvLabel
        } catch (_: Exception) {
        }
    }

    private fun removeTimerBubble() {
        timerView?.let { v ->
            try {
                windowManager?.removeView(v)
            } catch (_: Exception) {
            }
        }
        timerView = null
        timerTextView = null
        timerLabelView = null
    }

    private fun showDetoxFullscreenOverlay(target: String, message: String, seconds: Int) {
        if (!canDrawOverlays()) {
            redirectToHomeScreen()
            return
        }
        removeDetoxOverlay()

        val density = resources.displayMetrics.density
        val pad = (28 * density).toInt()

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F51E1B4B"))
            setPadding(pad, pad, pad, pad)
        }

        val badge = TextView(this).apply {
            text = "KOSHIRA HARD LOCK MODE ACTIVE"
            setTextColor(Color.parseColor("#C084FC"))
            textSize = 13f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
        }
        val title = TextView(this).apply {
            text = "Blocked: $target"
            setTextColor(Color.WHITE)
            textSize = 26f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(0, (14 * density).toInt(), 0, (12 * density).toInt())
        }
        val body = TextView(this).apply {
            text = message
            setTextColor(Color.parseColor("#E9D5FF"))
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, (24 * density).toInt())
        }
        val countdownTv = TextView(this).apply {
            text = "Blocked app — returning to Home in ${seconds}s"
            setTextColor(Color.parseColor("#FBBF24"))
            textSize = 18f
            setTypeface(null, Typeface.BOLD)
            gravity = Gravity.CENTER
        }

        root.addView(badge)
        root.addView(title)
        root.addView(body)
        root.addView(countdownTv)

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
            PixelFormat.TRANSLUCENT
        )

        try {
            windowManager?.addView(root, params)
            detoxView = root
        } catch (_: Exception) {
            redirectToHomeScreen()
            return
        }

        detoxCountdown = object : CountDownTimer(seconds * 1000L, 1000L) {
            override fun onTick(millisUntilFinished: Long) {
                val rem = ((millisUntilFinished + 999L) / 1000L).coerceAtLeast(1)
                countdownTv.text = "Blocked app — returning to Home in ${rem}s"
            }

            override fun onFinish() {
                removeDetoxOverlay()
                redirectToHomeScreen()
            }
        }.start()
    }

    private fun removeDetoxOverlay() {
        detoxCountdown?.cancel()
        detoxCountdown = null
        detoxView?.let { v ->
            try {
                windowManager?.removeView(v)
            } catch (_: Exception) {
            }
        }
        detoxView = null
    }

    private fun redirectToHomeScreen() {
        if (!KoshiraDetoxAccessibilityService.triggerGlobalHome()) {
            val home = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_HOME)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK
            }
            try {
                startActivity(home)
            } catch (_: Exception) {
            }
        }
    }

    private val usagePollRunnable = object : Runnable {
        override fun run() {
            if (!watchingUsageStats) return
            checkForegroundAppViaUsageStats()
            mainHandler.postDelayed(this, 1500L)
        }
    }

    private fun startUsageStatsWatcher() {
        if (watchingUsageStats) return
        watchingUsageStats = true
        mainHandler.post(usagePollRunnable)
    }

    private fun stopUsageStatsWatcher() {
        watchingUsageStats = false
        mainHandler.removeCallbacks(usagePollRunnable)
    }

    private fun checkForegroundAppViaUsageStats() {
        if (detoxView != null) return
        val prefs = getSharedPreferences(
            KoshiraDetoxAccessibilityService.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        if (!prefs.getBoolean(KoshiraDetoxAccessibilityService.KEY_ACTIVE, false)) return
        val allowlistMode = prefs.getBoolean(
            KoshiraDetoxAccessibilityService.KEY_ALLOWLIST_MODE,
            true
        )
        val allowedApps = prefs.getStringSet(
            KoshiraDetoxAccessibilityService.KEY_ALLOWED_APPS,
            emptySet()
        ) ?: emptySet()
        val blocked = prefs.getStringSet(
            KoshiraDetoxAccessibilityService.KEY_BLOCKED_TOKENS,
            emptySet()
        ) ?: emptySet()
        if (!allowlistMode && blocked.isEmpty()) return

        try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
            val now = System.currentTimeMillis()
            val stats = usm.queryUsageStats(
                UsageStatsManager.INTERVAL_DAILY,
                now - 10_000L,
                now
            )
            val recent = stats?.maxByOrNull { it.lastTimeUsed } ?: return
            val pkg = recent.packageName ?: return
            if (pkg == packageName ||
                KoshiraDetoxAccessibilityService.isSystemEssentialPackage(pkg, packageName)
            ) {
                return
            }

            val pkgNorm = pkg.lowercase().replace(Regex("[^a-z0-9]+"), "")
            val matchedTarget: String? = if (allowlistMode) {
                if (KoshiraDetoxAccessibilityService.isPackageAllowed(pkg, allowedApps)) {
                    null
                } else {
                    pkg.substringAfterLast('.').replaceFirstChar { it.uppercase() }
                }
            } else {
                blocked.firstOrNull { raw ->
                    val token = raw.lowercase().replace(Regex("[^a-z0-9]+"), "")
                    token.length >= 3 &&
                        (pkgNorm.contains(token) || pkg.equals(raw, ignoreCase = true))
                }
            }
            val matched = matchedTarget ?: return

            if (pkg == lastUsageBlockedPkg && now - lastUsageTriggerMs < 7000L) return
            lastUsageBlockedPkg = pkg
            lastUsageTriggerMs = now
            val goal = prefs.getString(
                KoshiraDetoxAccessibilityService.KEY_GOAL,
                "Stay focused. Your future self will thank you."
            ) ?: "Stay focused. Your future self will thank you."
            showDetoxFullscreenOverlay(matched, goal, 5)
        } catch (_: Exception) {
        }
    }

    private fun stopIfNothingActive() {
        if (timerView == null && detoxView == null && !watchingUsageStats) {
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    override fun onDestroy() {
        stopUsageStatsWatcher()
        removeTimerBubble()
        removeDetoxOverlay()
        super.onDestroy()
    }
}
