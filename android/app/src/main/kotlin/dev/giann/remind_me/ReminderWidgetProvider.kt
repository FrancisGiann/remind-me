package dev.giann.remind_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class ReminderWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { manager.updateAppWidget(it, createViews(context)) }
        scheduleDailyRefresh(context)
    }

    override fun onDisabled(context: Context) {
        val intent = Intent(context, WidgetRefreshReceiver::class.java).apply {
            action = "dev.giann.remind_me.action.WIDGET_REFRESH"
            data = android.net.Uri.parse("remindme://widget-refresh")
        }
        val flags = PendingIntent.FLAG_NO_CREATE or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        PendingIntent.getBroadcast(context, 7701, intent, flags)?.let {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(it)
            it.cancel()
        }
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ReminderWidgetProvider::class.java))
            ids.forEach { manager.updateAppWidget(it, createViews(context)) }
            if (ids.isNotEmpty()) scheduleDailyRefresh(context)
        }

        private fun createViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.reminder_widget)
            val now = System.currentTimeMillis()
            val schedule = try { JSONObject(ScheduleStore.load(context)) } catch (_: Exception) { JSONObject() }
            val reminders = schedule.optJSONArray("reminders") ?: JSONArray()
            val events = schedule.optJSONArray("events") ?: JSONArray()
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
            var nextReminder: JSONObject? = null
            var reminderAt: Long? = null
            var exactUnavailable = false
            var noWindowOccurrence = false
            for (index in 0 until reminders.length()) {
                val item = reminders.optJSONObject(index) ?: continue
                if (!item.optBoolean("active", true)) continue
                if (item.optBoolean("exact", false) && !exactAllowed) {
                    exactUnavailable = true
                    continue
                }
                val at = ScheduleStore.nextReminderAt(item, now)
                if (at == null) {
                    noWindowOccurrence = true
                    continue
                }
                if (reminderAt == null || at < reminderAt!!) {
                    nextReminder = item
                    reminderAt = at
                }
            }

            if (nextReminder == null) {
                views.setTextViewText(R.id.reminder_title, when {
                    exactUnavailable -> "Exact access needed"
                    noWindowOccurrence -> "No occurrence fits active hours"
                    else -> "No active reminders"
                })
                views.setTextViewText(R.id.reminder_detail, when {
                    exactUnavailable -> "Open Remind Me to choose timing"
                    noWindowOccurrence -> "Review the interval and window"
                    else -> "Add one in Remind Me"
                })
                views.setTextViewText(R.id.reminder_countdown, if (exactUnavailable || noWindowOccurrence) "Review" else "—")
            } else {
                views.setTextViewText(R.id.reminder_title, nextReminder!!.optString("title", "Reminder"))
                views.setTextViewText(R.id.reminder_detail, "Every ${intervalLabel(nextReminder!!.optLong("intervalMinutes", 0))} · ${formatDateTime(reminderAt!!)}")
                setCountdown(views, R.id.reminder_countdown, reminderAt!!, now)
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
            if (nextEvent == null) {
                views.setTextViewText(R.id.event_title, "No upcoming dates")
                views.setTextViewText(R.id.event_detail, "Add a birthday or monthsary")
                views.setTextViewText(R.id.event_countdown, "—")
            } else {
                views.setTextViewText(R.id.event_title, nextEvent!!.optString("title", "Upcoming date"))
                val allDay = nextEvent!!.optBoolean("allDay", false)
                views.setTextViewText(R.id.event_detail, if (allDay) {
                    "All day · ${relativeDay(eventAt!!, now)}"
                } else {
                    "${relativeDay(eventAt!!, now)} · ${formatTime(eventAt!!)}"
                })
                if (allDay) views.setTextViewText(R.id.event_countdown, "All day")
                else setCountdown(views, R.id.event_countdown, eventAt!!, now)
            }

            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
                val intent = PendingIntent.getActivity(context, 7702, launch, PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
                views.setOnClickPendingIntent(R.id.widget_root, intent)
            }
            return views
        }

        private fun setCountdown(views: RemoteViews, id: Int, target: Long, now: Long) {
            val until = (target - now).coerceAtLeast(0)
            val base = SystemClock.elapsedRealtime() + until
            views.setChronometer(id, base, "%s left", true)
            if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(id, true)
        }

        private fun scheduleDailyRefresh(context: Context) {
            val intent = Intent(context, WidgetRefreshReceiver::class.java).apply {
                action = "dev.giann.remind_me.action.WIDGET_REFRESH"
                data = android.net.Uri.parse("remindme://widget-refresh")
            }
            val pending = PendingIntent.getBroadcast(context, 7701, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
            val now = Calendar.getInstance()
            now.add(Calendar.DAY_OF_YEAR, 1)
            now.set(Calendar.HOUR_OF_DAY, 0)
            now.set(Calendar.MINUTE, 3)
            now.set(Calendar.SECOND, 0)
            now.set(Calendar.MILLISECOND, 0)
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).setInexactRepeating(
                AlarmManager.RTC, now.timeInMillis, AlarmManager.INTERVAL_DAY, pending
            )
        }

        private fun intervalLabel(minutes: Long): String = when {
            minutes >= 1440 && minutes % 1440 == 0L -> "${minutes / 1440}d"
            minutes >= 60 && minutes % 60 == 0L -> "${minutes / 60}h"
            else -> "${minutes}m"
        }

        private fun formatDateTime(at: Long): String = SimpleDateFormat("EEE · h:mm a", Locale.getDefault()).format(Date(at))
        private fun formatTime(at: Long): String = SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(at))

        private fun relativeDay(at: Long, now: Long): String {
            val start = Calendar.getInstance().apply { timeInMillis = now; set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0) }
            val target = Calendar.getInstance().apply { timeInMillis = at; set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0); set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0) }
            val cursor = start.clone() as Calendar
            var days = 0
            while (cursor.before(target) && days < 100_000) {
                cursor.add(Calendar.DAY_OF_YEAR, 1)
                days++
            }
            return when (days) {
                0 -> "Today"
                1 -> "Tomorrow"
                else -> "In $days days"
            }
        }
    }
}

class WidgetRefreshReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = ReminderWidgetProvider.updateAll(context)
}
