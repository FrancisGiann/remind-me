package dev.giann.remind_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.SizeF
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class ReminderWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { id ->
            manager.updateAppWidget(id, createViews(context, manager.getAppWidgetOptions(id)))
        }
        scheduleDailyRefresh(context)
        scheduleNextEventRefresh(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        manager.updateAppWidget(appWidgetId, createViews(context, newOptions))
    }

    override fun onDisabled(context: Context) {
        cancelRefresh(context, DAILY_REFRESH_REQUEST, DAILY_REFRESH_URI)
        cancelRefresh(context, EVENT_REFRESH_REQUEST, EVENT_REFRESH_URI)
    }

    companion object {
        private const val DAILY_REFRESH_REQUEST = 7701
        private const val EVENT_REFRESH_REQUEST = 7703
        private const val LAUNCH_REQUEST = 7702
        private const val DAILY_REFRESH_URI = "remindme://widget-refresh/daily"
        private const val EVENT_REFRESH_URI = "remindme://widget-refresh/event"
        private const val ACTION_WIDGET_REFRESH = "dev.giann.remind_me.action.WIDGET_REFRESH"

        private val LAYOUT_COMPACT = R.layout.reminder_widget_compact
        private val LAYOUT_WIDE = R.layout.reminder_widget_wide
        private val LAYOUT_EXPANDED = R.layout.reminder_widget

        private data class WidgetData(
            val reminderTitle: String,
            val reminderDetail: String,
            val reminderAt: Long?,
            val eventTitle: String,
            val eventDetail: String,
            val eventCountdown: String?,
            val eventTodayAt: Long?,
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ReminderWidgetProvider::class.java))
            ids.forEach { id ->
                manager.updateAppWidget(id, createViews(context, manager.getAppWidgetOptions(id)))
            }
            if (ids.isNotEmpty()) {
                scheduleDailyRefresh(context)
                scheduleNextEventRefresh(context)
            }
        }

        private fun createViews(context: Context, options: Bundle?): RemoteViews {
            val data = buildWidgetData(context)
            if (Build.VERSION.SDK_INT >= 31) {
                val layouts = linkedMapOf(
                    SizeF(120f, 110f) to buildViews(context, LAYOUT_COMPACT, data),
                    SizeF(240f, 110f) to buildViews(context, LAYOUT_WIDE, data),
                    SizeF(240f, 180f) to buildViews(context, LAYOUT_EXPANDED, data),
                )
                return RemoteViews(layouts)
            }
            return buildViews(context, legacyLayout(options), data)
        }

        private fun legacyLayout(options: Bundle?): Int {
            val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 120) ?: 120
            val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
            return when {
                width >= 240 && height >= 180 -> LAYOUT_EXPANDED
                width >= 240 -> LAYOUT_WIDE
                else -> LAYOUT_COMPACT
            }
        }

        private fun buildWidgetData(context: Context): WidgetData {
            val now = System.currentTimeMillis()
            val schedule = try {
                JSONObject(ScheduleStore.load(context))
            } catch (_: Exception) {
                JSONObject()
            }
            val reminders = schedule.optJSONArray("reminders") ?: JSONArray()
            val events = schedule.optJSONArray("events") ?: JSONArray()
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
            var nextReminder: JSONObject? = null
            var reminderAt: Long? = null
            var exactUnavailable = false
            var noWindowOccurrence = false
            var noAlertsRemain = false

            for (index in 0 until reminders.length()) {
                val item = reminders.optJSONObject(index) ?: continue
                if (!item.optBoolean("active", true)) continue
                val at = ScheduleStore.nextReminderAt(item, now)
                if (at == null) {
                    if (item.opt("endDate") is String) noAlertsRemain = true
                    else noWindowOccurrence = true
                    continue
                }
                if (item.optBoolean("exact", false) && !exactAllowed) {
                    exactUnavailable = true
                    continue
                }
                if (reminderAt == null || at < reminderAt!!) {
                    nextReminder = item
                    reminderAt = at
                }
            }

            val reminderTitle: String
            val reminderDetail: String
            if (nextReminder != null && reminderAt != null) {
                val interval = intervalLabel(nextReminder!!.optLong("intervalMinutes", 0))
                val endDate = (nextReminder!!.opt("endDate") as? String)
                    ?.let(::formatDateIdentifier)
                    ?.let { " · Ends $it" }
                    .orEmpty()
                reminderTitle = nextReminder!!.optString("title", "Reminder")
                reminderDetail = "Every $interval · ${formatDateTime(reminderAt!!)}$endDate"
            } else {
                reminderTitle = when {
                    exactUnavailable -> "Exact access needed"
                    noWindowOccurrence -> "No occurrence fits active hours"
                    noAlertsRemain -> "No alerts remaining"
                    else -> "No active reminders"
                }
                reminderDetail = when {
                    exactUnavailable -> "Open Remind Me to choose timing"
                    noWindowOccurrence -> "Review the interval and window"
                    noAlertsRemain -> "Edit the end date in Remind Me"
                    else -> "Add one in Remind Me"
                }
            }

            var nextEvent: JSONObject? = null
            var eventAt: Long? = null
            for (index in 0 until events.length()) {
                val item = events.optJSONObject(index) ?: continue
                val at = ScheduleStore.nextEventAt(item, now) ?: continue
                if (eventAt == null || at < eventAt!!) {
                    nextEvent = item
                    eventAt = at
                }
            }

            if (nextEvent == null || eventAt == null) {
                return WidgetData(
                    reminderTitle,
                    reminderDetail,
                    reminderAt,
                    "No upcoming dates",
                    "Add a date in Remind Me",
                    "—",
                    null,
                )
            }

            val allDay = nextEvent!!.optBoolean("allDay", false)
            val days = localDayDifference(now, eventAt!!)
            val eventDetail: String
            val eventCountdown: String?
            val eventTodayAt: Long?
            if (allDay) {
                eventDetail = "All day"
                eventCountdown = if (days == 0) "Today" else "$days days left"
                eventTodayAt = null
            } else {
                eventDetail = "${if (days == 0) "Today" else relativeDay(days)} · ${formatTime(eventAt!!)}"
                if (days == 0) {
                    eventCountdown = null
                    eventTodayAt = eventAt
                } else {
                    eventCountdown = "$days days left"
                    eventTodayAt = null
                }
            }
            return WidgetData(
                reminderTitle,
                reminderDetail,
                reminderAt,
                nextEvent!!.optString("title", "Upcoming date"),
                eventDetail,
                eventCountdown,
                eventTodayAt,
            )
        }

        private fun buildViews(context: Context, layout: Int, data: WidgetData): RemoteViews {
            val views = RemoteViews(context.packageName, layout)
            val now = System.currentTimeMillis()
            views.setTextViewText(R.id.reminder_title, data.reminderTitle)
            views.setTextViewText(R.id.reminder_detail, data.reminderDetail)
            if (data.reminderAt != null && data.reminderAt > now) {
                setCountdown(views, R.id.reminder_countdown, data.reminderAt, now, "%s left")
            } else {
                views.setTextViewText(R.id.reminder_countdown, "—")
            }

            views.setTextViewText(R.id.event_title, data.eventTitle)
            views.setTextViewText(R.id.event_detail, data.eventDetail)
            if (data.eventTodayAt != null && data.eventTodayAt > now) {
                views.setViewVisibility(R.id.event_countdown, android.view.View.GONE)
                views.setViewVisibility(R.id.event_today_countdown, android.view.View.VISIBLE)
                setCountdown(views, R.id.event_today_countdown, data.eventTodayAt, now, "%s today")
            } else {
                views.setViewVisibility(R.id.event_today_countdown, android.view.View.GONE)
                views.setViewVisibility(R.id.event_countdown, android.view.View.VISIBLE)
                val countdown = if (data.eventTodayAt != null && data.eventTodayAt <= now) {
                    "Due now"
                } else {
                    data.eventCountdown ?: "—"
                }
                views.setTextViewText(R.id.event_countdown, countdown)
            }

            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
                val intent = PendingIntent.getActivity(
                    context,
                    LAUNCH_REQUEST,
                    launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or
                        if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0,
                )
                views.setOnClickPendingIntent(R.id.widget_root, intent)
            }
            return views
        }

        private fun setCountdown(
            views: RemoteViews,
            viewId: Int,
            target: Long,
            now: Long,
            format: String,
        ) {
            val until = (target - now).coerceAtLeast(0)
            val base = SystemClock.elapsedRealtime() + until
            views.setChronometer(viewId, base, format, true)
            if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(viewId, true)
        }

        private fun scheduleDailyRefresh(context: Context) {
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val pending = refreshPendingIntent(context, DAILY_REFRESH_REQUEST, DAILY_REFRESH_URI)
            val next = Calendar.getInstance().apply {
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 3)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            manager.setInexactRepeating(
                AlarmManager.RTC,
                next.timeInMillis,
                AlarmManager.INTERVAL_DAY,
                pending,
            )
        }

        private fun scheduleNextEventRefresh(context: Context) {
            val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val now = System.currentTimeMillis()
            val schedule = try {
                JSONObject(ScheduleStore.load(context))
            } catch (_: Exception) {
                JSONObject()
            }
            val events = schedule.optJSONArray("events") ?: JSONArray()
            var nextTransition: Long? = null
            for (index in 0 until events.length()) {
                val event = events.optJSONObject(index) ?: continue
                if (event.optBoolean("allDay", false)) continue
                val at = ScheduleStore.nextEventAt(event, now) ?: continue
                if (nextTransition == null || at < nextTransition!!) nextTransition = at
            }
            val pending = refreshPendingIntent(context, EVENT_REFRESH_REQUEST, EVENT_REFRESH_URI)
            if (nextTransition == null) {
                manager.cancel(pending)
                pending.cancel()
                return
            }
            val triggerAt = maxOf(nextTransition!! + 60_000L, now + 60_000L)
            if (Build.VERSION.SDK_INT >= 23) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            } else {
                manager.set(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            }
        }

        private fun refreshPendingIntent(context: Context, requestCode: Int, dataUri: String): PendingIntent {
            val intent = Intent(context, WidgetRefreshReceiver::class.java).apply {
                action = ACTION_WIDGET_REFRESH
                data = android.net.Uri.parse(dataUri)
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0,
            )
        }

        private fun cancelRefresh(context: Context, requestCode: Int, dataUri: String) {
            val intent = Intent(context, WidgetRefreshReceiver::class.java).apply {
                action = ACTION_WIDGET_REFRESH
                data = android.net.Uri.parse(dataUri)
            }
            val flags = PendingIntent.FLAG_NO_CREATE or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
            PendingIntent.getBroadcast(context, requestCode, intent, flags)?.let {
                (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(it)
                it.cancel()
            }
        }

        private fun intervalLabel(minutes: Long): String = when {
            minutes >= 1440 && minutes % 1440 == 0L -> "${minutes / 1440}d"
            minutes >= 60 && minutes % 60 == 0L -> "${minutes / 60}h"
            else -> "${minutes}m"
        }

        private fun formatDateTime(at: Long): String = SimpleDateFormat("EEE · h:mm a", Locale.getDefault()).format(Date(at))
        private fun formatTime(at: Long): String = SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(at))
        private fun formatDateIdentifier(value: String): String = try {
            val parts = value.split('-')
            "${monthName(parts[1].toInt())} ${parts[2].toInt()}"
        } catch (_: Exception) {
            value
        }

        private fun monthName(month: Int): String = when (month) {
            1 -> "Jan"
            2 -> "Feb"
            3 -> "Mar"
            4 -> "Apr"
            5 -> "May"
            6 -> "Jun"
            7 -> "Jul"
            8 -> "Aug"
            9 -> "Sep"
            10 -> "Oct"
            11 -> "Nov"
            else -> "Dec"
        }

        private fun relativeDay(days: Int): String = when (days) {
            0 -> "Today"
            1 -> "Tomorrow"
            else -> "In $days days"
        }

        private fun localDayDifference(from: Long, to: Long): Int {
            val cursor = Calendar.getInstance().apply {
                timeInMillis = from
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val target = Calendar.getInstance().apply {
                timeInMillis = to
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            var days = 0
            while (cursor.before(target) && days < 100_000) {
                cursor.add(Calendar.DAY_OF_YEAR, 1)
                days++
            }
            return days
        }
    }
}

class WidgetRefreshReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = ReminderWidgetProvider.updateAll(context)
}
