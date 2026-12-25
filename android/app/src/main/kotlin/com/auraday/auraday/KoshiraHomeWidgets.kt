package com.auraday.auraday

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shared state + broadcast coordinator for all 4 Koshira native Android
 * home-screen widgets (Todo, Calendar, Focus/Research, Detox/Hard Lock).
 */
object KoshiraWidgetSync {
    const val PREFS_NAME = "koshira_widget_state"
    const val KEY_TODO_JSON = "todo_json"
    const val KEY_CALENDAR_JSON = "calendar_json"
    const val KEY_CALENDAR_SYNCED = "calendar_last_synced"
    const val KEY_FOCUS_JSON = "focus_json"
    const val KEY_DETOX_JSON = "detox_json"
    const val KEY_PENDING_ACTIONS = "pending_actions"

    const val ACTION_COMPLETE_TODO = "com.koshira.app.WIDGET_COMPLETE_TODO"
    const val ACTION_TOGGLE_FOCUS = "com.koshira.app.WIDGET_TOGGLE_FOCUS"
    const val ACTION_START_DETOX = "com.koshira.app.WIDGET_START_DETOX"
    const val EXTRA_TASK_ID = "task_id"
    const val EXTRA_WIDGET_DEEP_ACTION = "koshira_widget_deep_action"

    fun saveAndRefreshAll(context: Context, payload: Map<String, Any?>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val edit = prefs.edit()
        (payload["todosJson"] as? String)?.let { edit.putString(KEY_TODO_JSON, it) }
        (payload["calendarJson"] as? String)?.let { edit.putString(KEY_CALENDAR_JSON, it) }
        (payload["calendarLastSynced"] as? String)?.let { edit.putString(KEY_CALENDAR_SYNCED, it) }
        (payload["focusJson"] as? String)?.let { edit.putString(KEY_FOCUS_JSON, it) }
        (payload["detoxJson"] as? String)?.let { edit.putString(KEY_DETOX_JSON, it) }
        edit.apply()
        refreshAllWidgets(context)
    }

    fun enqueuePendingAction(context: Context, actionType: String, value: String = "") {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val existing = try {
            JSONArray(prefs.getString(KEY_PENDING_ACTIONS, "[]"))
        } catch (_: Exception) {
            JSONArray()
        }
        existing.put(
            JSONObject().apply {
                put("type", actionType)
                put("value", value)
                put("ts", System.currentTimeMillis())
            }
        )
        prefs.edit().putString(KEY_PENDING_ACTIONS, existing.toString()).apply()
        MainActivity.deliverWidgetActionToFlutter(actionType, value)
    }

    fun consumePendingActions(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val json = prefs.getString(KEY_PENDING_ACTIONS, "[]") ?: "[]"
        prefs.edit().putString(KEY_PENDING_ACTIONS, "[]").apply()
        return json
    }

    fun refreshAllWidgets(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val providers = listOf(
            KoshiraTodoWidgetProvider::class.java,
            KoshiraCalendarWidgetProvider::class.java,
            KoshiraFocusWidgetProvider::class.java,
            KoshiraDetoxWidgetProvider::class.java
        )
        for (cls in providers) {
            val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
            if (ids.isNotEmpty()) {
                val intent = Intent(context, cls).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                }
                context.sendBroadcast(intent)
            }
        }
    }

    fun buildLaunchAppPendingIntent(
        context: Context,
        requestCode: Int,
        deepAction: String = "open_home"
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_WIDGET_DEEP_ACTION, deepAction)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }
}

class KoshiraTodoWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == KoshiraWidgetSync.ACTION_COMPLETE_TODO) {
            val taskId = intent.getStringExtra(KoshiraWidgetSync.EXTRA_TASK_ID) ?: return
            // Optimistically remove completed item from cached widget list immediately
            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            try {
                val arr = JSONArray(prefs.getString(KoshiraWidgetSync.KEY_TODO_JSON, "[]"))
                val next = JSONArray()
                for (i in 0 until arr.length()) {
                    val obj = arr.getJSONObject(i)
                    if (obj.optString("id") != taskId) {
                        next.put(obj)
                    }
                }
                prefs.edit().putString(KoshiraWidgetSync.KEY_TODO_JSON, next.toString()).apply()
            } catch (_: Exception) {
            }
            KoshiraWidgetSync.enqueuePendingAction(context, "complete_todo", taskId)
            KoshiraWidgetSync.refreshAllWidgets(context)
        }
    }

    companion object {
        private val itemIds = intArrayOf(
            R.id.widget_todo_item_0,
            R.id.widget_todo_item_1,
            R.id.widget_todo_item_2,
            R.id.widget_todo_item_3
        )

        fun updateWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_todo)
            views.setOnClickPendingIntent(
                R.id.widget_todo_title,
                KoshiraWidgetSync.buildLaunchAppPendingIntent(context, 5100, "open_tasks")
            )
            views.setOnClickPendingIntent(
                R.id.widget_todo_add_btn,
                KoshiraWidgetSync.buildLaunchAppPendingIntent(context, 5101, "quick_add")
            )

            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            val syncedText = prefs.getString(
                KoshiraWidgetSync.KEY_CALENDAR_SYNCED,
                "Device + .ics · Local"
            ) ?: "Device + .ics · Local"
            views.setTextViewText(R.id.widget_calendar_subtitle, syncedText)

            val arr = try {
                JSONArray(prefs.getString(KoshiraWidgetSync.KEY_TODO_JSON, "[]"))
            } catch (_: Exception) {
                JSONArray()
            }

            if (arr.length() == 0) {
                views.setViewVisibility(R.id.widget_todo_empty, View.VISIBLE)
                for (id in itemIds) views.setViewVisibility(id, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_todo_empty, View.GONE)
                for (i in itemIds.indices) {
                    if (i < arr.length()) {
                        val obj = arr.getJSONObject(i)
                        val taskId = obj.optString("id")
                        val title = obj.optString("title")
                        views.setViewVisibility(itemIds[i], View.VISIBLE)
                        views.setTextViewText(itemIds[i], "☐  $title")

                        val completeIntent = Intent(context, KoshiraTodoWidgetProvider::class.java).apply {
                            action = KoshiraWidgetSync.ACTION_COMPLETE_TODO
                            putExtra(KoshiraWidgetSync.EXTRA_TASK_ID, taskId)
                        }
                        val pi = PendingIntent.getBroadcast(
                            context,
                            5110 + i,
                            completeIntent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                        )
                        views.setOnClickPendingIntent(itemIds[i], pi)
                    } else {
                        views.setViewVisibility(itemIds[i], View.GONE)
                    }
                }
            }
            mgr.updateAppWidget(widgetId, views)
        }
    }
}

class KoshiraCalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    companion object {
        private val itemIds = intArrayOf(
            R.id.widget_calendar_item_0,
            R.id.widget_calendar_item_1,
            R.id.widget_calendar_item_2
        )

        fun updateWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_calendar)
            views.setOnClickPendingIntent(
                R.id.widget_calendar_root,
                KoshiraWidgetSync.buildLaunchAppPendingIntent(context, 5200, "open_calendar")
            )

            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            val syncedText = prefs.getString(
                KoshiraWidgetSync.KEY_CALENDAR_SYNCED,
                "Device + .ics · Local"
            ) ?: "Device + .ics · Local"
            views.setTextViewText(R.id.widget_calendar_subtitle, syncedText)

            val arr = try {
                JSONArray(prefs.getString(KoshiraWidgetSync.KEY_CALENDAR_JSON, "[]"))
            } catch (_: Exception) {
                JSONArray()
            }

            if (arr.length() == 0) {
                views.setViewVisibility(R.id.widget_calendar_empty, View.VISIBLE)
                for (id in itemIds) views.setViewVisibility(id, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_calendar_empty, View.GONE)
                for (i in itemIds.indices) {
                    if (i < arr.length()) {
                        val obj = arr.getJSONObject(i)
                        val time = obj.optString("time")
                        val title = obj.optString("title")
                        val src = obj.optString("source")
                        val badge = if (src.isNotEmpty()) " ($src)" else ""
                        views.setViewVisibility(itemIds[i], View.VISIBLE)
                        views.setTextViewText(itemIds[i], "• $time · $title$badge")
                    } else {
                        views.setViewVisibility(itemIds[i], View.GONE)
                    }
                }
            }
            mgr.updateAppWidget(widgetId, views)
        }
    }
}

class KoshiraFocusWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == KoshiraWidgetSync.ACTION_TOGGLE_FOCUS) {
            KoshiraWidgetSync.enqueuePendingAction(context, "toggle_focus", "")
            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(KoshiraWidgetSync.EXTRA_WIDGET_DEEP_ACTION, "toggle_focus")
            }
            try {
                context.startActivity(open)
            } catch (_: Exception) {
            }
            KoshiraWidgetSync.refreshAllWidgets(context)
        }
    }

    companion object {
        fun updateWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_focus)
            views.setOnClickPendingIntent(
                R.id.widget_focus_root,
                KoshiraWidgetSync.buildLaunchAppPendingIntent(context, 5300, "open_focus")
            )

            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            val obj = try {
                JSONObject(prefs.getString(KoshiraWidgetSync.KEY_FOCUS_JSON, "{}"))
            } catch (_: Exception) {
                JSONObject()
            }
            val label = obj.optString("label", "Research Mode")
            val timeText = obj.optString("timeText", "25:00")
            val running = obj.optBoolean("running", false)

            views.setTextViewText(R.id.widget_focus_label, label)
            views.setTextViewText(R.id.widget_focus_timer, timeText)
            views.setTextViewText(
                R.id.widget_focus_toggle_btn,
                if (running) "Pause Session" else "Start Research"
            )

            val toggleIntent = Intent(context, KoshiraFocusWidgetProvider::class.java).apply {
                action = KoshiraWidgetSync.ACTION_TOGGLE_FOCUS
            }
            val pi = PendingIntent.getBroadcast(
                context,
                5301,
                toggleIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_focus_toggle_btn, pi)
            mgr.updateAppWidget(widgetId, views)
        }
    }
}

class KoshiraDetoxWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == KoshiraWidgetSync.ACTION_START_DETOX) {
            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            val obj = try {
                JSONObject(prefs.getString(KoshiraWidgetSync.KEY_DETOX_JSON, "{}"))
            } catch (_: Exception) {
                JSONObject()
            }
            // Respect unbreakable scheduled Hard Lock: never unlock/stop from widget when locked
            val active = obj.optBoolean("active", false)
            if (!active) {
                KoshiraWidgetSync.enqueuePendingAction(context, "start_detox", "")
                val open = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra(KoshiraWidgetSync.EXTRA_WIDGET_DEEP_ACTION, "start_detox")
                }
                try {
                    context.startActivity(open)
                } catch (_: Exception) {
                }
            }
            KoshiraWidgetSync.refreshAllWidgets(context)
        }
    }

    companion object {
        fun updateWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val views = RemoteViews(context.packageName, R.layout.widget_detox)
            views.setOnClickPendingIntent(
                R.id.widget_detox_root,
                KoshiraWidgetSync.buildLaunchAppPendingIntent(context, 5400, "open_focus")
            )

            val prefs = context.getSharedPreferences(KoshiraWidgetSync.PREFS_NAME, Context.MODE_PRIVATE)
            val obj = try {
                JSONObject(prefs.getString(KoshiraWidgetSync.KEY_DETOX_JSON, "{}"))
            } catch (_: Exception) {
                JSONObject()
            }
            val statusText = obj.optString("status", "Hard Lock · Ready")
            val timeText = obj.optString("timeText", "45:00")
            val active = obj.optBoolean("active", false)
            val hardLocked = obj.optBoolean("hardLocked", false)

            views.setTextViewText(R.id.widget_detox_status, statusText)
            views.setTextViewText(R.id.widget_detox_timer, timeText)
            views.setTextViewText(
                R.id.widget_detox_action_btn,
                when {
                    hardLocked -> "Hard Locked"
                    active -> "Lock Active"
                    else -> "Start Lock"
                }
            )

            val startIntent = Intent(context, KoshiraDetoxWidgetProvider::class.java).apply {
                action = KoshiraWidgetSync.ACTION_START_DETOX
            }
            val pi = PendingIntent.getBroadcast(
                context,
                5401,
                startIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_detox_action_btn, pi)
            mgr.updateAppWidget(widgetId, views)
        }
    }
}
