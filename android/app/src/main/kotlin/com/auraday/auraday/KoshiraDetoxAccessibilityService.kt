package com.auraday.auraday

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import androidx.core.content.ContextCompat

/**
 * Monitors foreground app launches in the background when Koshira Detox / Hard
 * Lock Mode is active.
 * - In Allowlist Mode (default for Hard Lock): permits ONLY Koshira, essential
 *   OS apps (launcher, SystemUI, phone/dialer, keyboard), and user-selected
 *   allowed apps — locking EVERY OTHER app on the device with a 5-second
 *   Hard Lock overlay and GLOBAL_ACTION_HOME.
 * - During an active scheduled Hard Lock: blocks opening Koshira's App Info,
 *   Uninstall, Force Stop, Device Admin disable, or Accessibility settings
 *   screens so Hard Lock cannot be bypassed by uninstalling Koshira.
 */
class KoshiraDetoxAccessibilityService : AccessibilityService() {
    companion object {
        const val PREFS_NAME = "koshira_detox_native_prefs"
        const val KEY_ACTIVE = "detox_active"
        const val KEY_ALLOWLIST_MODE = "allowlist_mode"
        const val KEY_ALLOWED_APPS = "allowed_apps"
        const val KEY_BLOCKED_TOKENS = "blocked_tokens"
        const val KEY_HARD_LOCK_ACTIVE = "hard_lock_active"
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

        fun isSystemEssentialPackage(pkg: String, selfPkg: String): Boolean {
            val p = pkg.lowercase()
            return p.isEmpty() ||
                p == selfPkg.lowercase() ||
                p.contains("launcher") ||
                p.contains("trebuchet") ||
                p.contains("nexuslauncher") ||
                p == "com.android.systemui" ||
                p.contains("inputmethod") ||
                p.contains("gboard") ||
                p.contains("swiftkey") ||
                p.contains("dialer") ||
                p.contains("telecom") ||
                p.contains("incallui") ||
                p.contains("emergency") ||
                p == "android"
        }

        fun isPackageAllowed(pkg: String, allowedTokens: Set<String>): Boolean {
            val pkgNorm = pkg.lowercase().replace(Regex("[^a-z0-9]+"), "")
            return allowedTokens.any { raw ->
                val token = raw.lowercase().replace(Regex("[^a-z0-9]+"), "")
                token.length >= 2 && (pkgNorm.contains(token) || pkg.equals(raw, ignoreCase = true))
            }
        }
    }

    private var lastTriggerPackage: String = ""
    private var lastTriggerTimeMs: Long = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    private fun isAntiUninstallSettingsScreen(pkg: String, event: AccessibilityEvent): Boolean {
        val p = pkg.lowercase()
        val isSettingsOrInstaller = p.contains("packageinstaller") ||
            p == "com.android.settings" ||
            p.contains("permissioncontroller")
        if (!isSettingsOrInstaller) return false

        val textBlob = buildString {
            event.text?.forEach { append(it).append(' ') }
            event.contentDescription?.let { append(it).append(' ') }
            event.className?.let { append(it).append(' ') }
            try {
                val root = rootInActiveWindow
                if (root != null) {
                    val nodes = root.findAccessibilityNodeInfosByText("Koshira")
                    if (!nodes.isNullOrEmpty()) append("koshira ")
                    val adminNodes = root.findAccessibilityNodeInfosByText("Device admin")
                    if (!adminNodes.isNullOrEmpty()) append("device admin ")
                    val uninstNodes = root.findAccessibilityNodeInfosByText("Uninstall")
                    if (!uninstNodes.isNullOrEmpty()) append("uninstall ")
                }
            } catch (_: Exception) {
            }
        }.lowercase()

        if (p.contains("packageinstaller")) {
            return textBlob.contains("koshira") || textBlob.contains("uninstall") || textBlob.contains("auraday")
        }
        return textBlob.contains("koshira") ||
            textBlob.contains("auraday") ||
            textBlob.contains("device admin") ||
            (textBlob.contains("accessibility") && textBlob.contains("koshira"))
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
            event.eventType != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED
        ) {
            return
        }
        val pkg = event.packageName?.toString()?.trim().orEmpty()
        if (pkg.isEmpty() || pkg == packageName) return

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return

        val hardLockActive = prefs.getBoolean(KEY_HARD_LOCK_ACTIVE, false)

        // Anti-uninstall & anti-tamper guard during active Hard Lock Mode
        if (hardLockActive && isAntiUninstallSettingsScreen(pkg, event)) {
            performGlobalAction(GLOBAL_ACTION_HOME)
            launchOverlay("Koshira Hard Lock Protection", "App Info & Uninstall are locked until your Hard Lock schedule finishes.")
            return
        }

        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            return
        }

        if (isSystemEssentialPackage(pkg, packageName)) return

        val allowlistMode = prefs.getBoolean(KEY_ALLOWLIST_MODE, true)
        val blockedTarget: String? = if (allowlistMode) {
            val allowed = prefs.getStringSet(KEY_ALLOWED_APPS, emptySet()) ?: emptySet()
            if (isPackageAllowed(pkg, allowed)) {
                null
            } else {
                // Friendly short label from package name
                pkg.substringAfterLast('.').replaceFirstChar { it.uppercase() }
            }
        } else {
            val blocked = prefs.getStringSet(KEY_BLOCKED_TOKENS, emptySet()) ?: emptySet()
            if (blocked.isEmpty()) {
                null
            } else {
                val pkgNorm = pkg.lowercase().replace(Regex("[^a-z0-9]+"), "")
                blocked.firstOrNull { raw ->
                    val token = raw.lowercase().replace(Regex("[^a-z0-9]+"), "")
                    token.length >= 3 && (pkgNorm.contains(token) || pkg.equals(raw, ignoreCase = true))
                }
            }
        }

        if (blockedTarget == null) return

        val now = System.currentTimeMillis()
        if (pkg == lastTriggerPackage && now - lastTriggerTimeMs < 7000L) {
            return
        }
        lastTriggerPackage = pkg
        lastTriggerTimeMs = now

        val goal = prefs.getString(KEY_GOAL, "Stay focused on your goal.") ?: "Stay focused on your goal."
        launchOverlay(blockedTarget, goal)
    }

    private fun launchOverlay(target: String, message: String) {
        Handler(Looper.getMainLooper()).post {
            val intent = Intent(this, KoshiraOverlayService::class.java).apply {
                action = KoshiraOverlayService.ACTION_SHOW_DETOX
                putExtra(KoshiraOverlayService.EXTRA_TARGET, target)
                putExtra(KoshiraOverlayService.EXTRA_MESSAGE, message)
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
