package com.auraday.auraday

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent

/**
 * Optional Device Administrator receiver enabling anti-uninstall protection
 * during active Koshira Hard Lock Mode windows. While active, Android blocks
 * uninstalling Koshira directly until Hard Lock finishes and the user chooses
 * to disable Device Admin.
 */
class KoshiraDeviceAdminReceiver : DeviceAdminReceiver() {
    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        val prefs = context.getSharedPreferences(
            KoshiraDetoxAccessibilityService.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val hardLockActive = prefs.getBoolean(
            KoshiraDetoxAccessibilityService.KEY_HARD_LOCK_ACTIVE,
            false
        )
        return if (hardLockActive) {
            "Koshira Hard Lock Mode is currently active. Stay on track until your scheduled window ends."
        } else {
            "Disabling Device Admin removes Koshira's Hard Lock anti-uninstall protection."
        }
    }
}
