package com.auraday.auraday

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import androidx.core.content.ContextCompat

/**
 * Monitors foreground app launches in the background when Koshira Detox Mode is
 * active. Immediately displays the system-level 5-second Detox overlay and
 * returns the user to the Home screen via GLOBAL_ACTION_HOME.
 */
class KoshiraDetoxAccessibilityService : AccessibilityService() {
    companion object {
        const val PREFS_NAME = "koshira_detox_native_prefs"
        const val KEY_ACTIVE = "detox_active"
        const val KEY_BLOCKED_TOKENS = "blocked_tokens"
        const val KEY_GOAL = "detox_goal"

        @Volatile
        var instance: KoshiraDetoxAccessibilityService? = null

        fun triggerGlobalHome(): Boolean {
            return try {
                instance?.performGlobalAction(GLOBAL_ACTION_HOME) ?: false
            } catch (_: Exception) {
                false
            }
        }
    }

    private var lastTriggerPackage: String = ""
    private var lastTriggerTimeMs: Long = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            return
        }
        val pkg = event.packageName?.toString()?.trim().orEmpty()
        if (pkg.isEmpty() || pkg == packageName || pkg.contains("launcher") || pkg == "com.android.systemui") {
            return
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return

        val blocked = prefs.getStringSet(KEY_BLOCKED_TOKENS, emptySet()) ?: emptySet()
        if (blocked.isEmpty()) return

        val pkgNorm = pkg.lowercase().replace(Regex("[^a-z0-9]+"), "")
        val matched = blocked.firstOrNull { raw ->
            val token = raw.lowercase().replace(Regex("[^a-z0-9]+"), "")
            token.length >= 3 && (pkgNorm.contains(token) || pkg.equals(raw, ignoreCase = true))
        } ?: return

        val now = System.currentTimeMillis()
        if (pkg == lastTriggerPackage && now - lastTriggerTimeMs < 7000L) {
            return
        }
        lastTriggerPackage = pkg
        lastTriggerTimeMs = now

        val goal = prefs.getString(KEY_GOAL, "Stay focused on your goal.") ?: "Stay focused on your goal."
        Handler(Looper.getMainLooper()).post {
            val intent = Intent(this, KoshiraOverlayService::class.java).apply {
                action = KoshiraOverlayService.ACTION_SHOW_DETOX
                putExtra(KoshiraOverlayService.EXTRA_TARGET, matched)
                putExtra(KoshiraOverlayService.EXTRA_MESSAGE, goal)
                putExtra(KoshiraOverlayService.EXTRA_COUNTDOWN, 5)
            }
            try {
                ContextCompat.startForegroundService(this, intent)
            } catch (_: Exception) {
                performGlobalAction(GLOBAL_ACTION_HOME)
            }
        }
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }
}
