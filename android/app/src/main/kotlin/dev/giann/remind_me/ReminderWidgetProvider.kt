package dev.giann.remind_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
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
            manager.updateAppWidget(id, WidgetContent.combinedViews(context, manager.getAppWidgetOptions(id)))
        }
        WidgetContent.reconcileRefreshes(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        manager.updateAppWidget(appWidgetId, WidgetContent.combinedViews(context, newOptions))
    }

    override fun onDisabled(context: Context) = WidgetContent.reconcileRefreshes(context)
}

internal object WidgetContent {
    private const val DAILY_REFRESH_REQUEST = 7701
    private const val LAUNCH_REQUEST = 7702
    private const val EVENT_REFRESH_REQUEST = 7703
    private const val DAILY_REFRESH_URI = "remindme://widget-refresh/daily"
    private const val EVENT_REFRESH_URI = "remindme://widget-refresh/event"
    private const val ACTION_WIDGET_REFRESH = "dev.giann.remind_me.action.WIDGET_REFRESH"

    private val reminderCompact = R.layout.reminder_widget_compact
    private val reminderWide = R.layout.reminder_widget_wide
    private val reminderExpanded = R.layout.reminder_widget
    private val reminderTall = R.layout.reminder_widget_tall
    private val eventCompact = R.layout.event_widget_compact
    private val eventWide = R.layout.event_widget_wide
    private val eventExpanded = R.layout.event_widget
    private val eventTall = R.layout.event_widget_tall
    private val nextReminderCompact = R.layout.next_reminder_widget_compact
    private val nextReminderWide = R.layout.next_reminder_widget_wide
    private val nextReminderExpanded = R.layout.next_reminder_widget
    private val nextReminderTall = R.layout.next_reminder_widget_tall

    private data class ReminderContent(
        val title: String,
        val time: String,
        val detail: String,
    )

    private data class EventContent(
        val countdown: String,
        val title: String,
        val detail: String,
        val todayAt: Long? = null,
    )

    fun combinedViews(context: Context, options: Bundle?): RemoteViews {
        val reminder = buildReminderContent(context)
        val event = buildEventContent(context)
        if (Build.VERSION.SDK_INT >= 31) {
            return RemoteViews(
                linkedMapOf(
                    SizeF(120f, 110f) to buildCombined(context, reminderCompact, reminder, event, compact = true),
                    SizeF(120f, 240f) to buildCombined(context, reminderTall, reminder, event),
                    SizeF(240f, 110f) to buildCombined(context, reminderWide, reminder, event),
                    SizeF(240f, 180f) to buildCombined(context, reminderExpanded, reminder, event),
                ),
            )
        }
        return buildCombined(context, combinedLayout(options), reminder, event, compact = combinedLayout(options) == reminderCompact)
    }

    fun nextReminderViews(context: Context, options: Bundle?): RemoteViews {
        val content = buildReminderContent(context)
        if (Build.VERSION.SDK_INT >= 31) {
            return RemoteViews(
                linkedMapOf(
                    SizeF(120f, 110f) to buildNextReminder(context, nextReminderCompact, content),
                    SizeF(120f, 240f) to buildNextReminder(context, nextReminderTall, content),
                    SizeF(240f, 110f) to buildNextReminder(context, nextReminderWide, content),
                    SizeF(240f, 180f) to buildNextReminder(context, nextReminderExpanded, content),
                ),
            )
        }
        return buildNextReminder(context, nextReminderLayout(options), content)
    }

    fun eventViews(context: Context, options: Bundle?): RemoteViews {
        val content = buildEventContent(context)
        if (Build.VERSION.SDK_INT >= 31) {
            return RemoteViews(
                linkedMapOf(
                    SizeF(120f, 110f) to buildEvent(context, eventCompact, content),
                    SizeF(120f, 240f) to buildEvent(context, eventTall, content),
                    SizeF(240f, 110f) to buildEvent(context, eventWide, content),
                    SizeF(240f, 180f) to buildEvent(context, eventExpanded, content),
                ),
            )
        }
        return buildEvent(context, eventLayout(options), content)
    }

    fun updateAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val reminderIds = manager.getAppWidgetIds(ComponentName(context, ReminderWidgetProvider::class.java))
        val nextReminderIds = manager.getAppWidgetIds(ComponentName(context, NextReminderWidgetProvider::class.java))
        val eventIds = manager.getAppWidgetIds(ComponentName(context, EventCountdownWidgetProvider::class.java))
        reminderIds.forEach { id ->
            manager.updateAppWidget(id, combinedViews(context, manager.getAppWidgetOptions(id)))
        }
        nextReminderIds.forEach { id ->
            manager.updateAppWidget(id, nextReminderViews(context, manager.getAppWidgetOptions(id)))
        }
        eventIds.forEach { id ->
            manager.updateAppWidget(id, eventViews(context, manager.getAppWidgetOptions(id)))
        }
        reconcileRefreshes(context, reminderIds.isNotEmpty() || nextReminderIds.isNotEmpty() || eventIds.isNotEmpty())
    }

    fun reconcileRefreshes(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val hasWidgets = manager.getAppWidgetIds(ComponentName(context, ReminderWidgetProvider::class.java)).isNotEmpty() ||
            manager.getAppWidgetIds(ComponentName(context, NextReminderWidgetProvider::class.java)).isNotEmpty() ||
            manager.getAppWidgetIds(ComponentName(context, EventCountdownWidgetProvider::class.java)).isNotEmpty()
        reconcileRefreshes(context, hasWidgets)
    }

    private fun reconcileRefreshes(context: Context, hasWidgets: Boolean) {
        if (!hasWidgets) {
            cancelRefresh(context, DAILY_REFRESH_REQUEST, DAILY_REFRESH_URI)
            cancelRefresh(context, EVENT_REFRESH_REQUEST, EVENT_REFRESH_URI)
            return
        }
        scheduleDailyRefresh(context)
        scheduleNextEventRefresh(context)
    }

    private fun buildReminderContent(context: Context): ReminderContent {
        val now = System.currentTimeMillis()
        val schedule = readSchedule(context)
        val reminders = schedule.optJSONArray("reminders") ?: JSONArray()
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
                if (item.optBoolean("activeHours", false)) noWindowOccurrence = true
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

        if (nextReminder == null || reminderAt == null) {
            return when {
                exactUnavailable -> ReminderContent(
                    "Exact access needed",
                    "Open settings",
                    "Enable exact alarms to show this reminder.",
                )
                noWindowOccurrence -> ReminderContent(
                    "No active occurrence",
                    "Check schedule",
                    "Review the reminder's active hours.",
                )
                noAlertsRemain -> ReminderContent(
                    "No alerts remaining",
                    "All done",
                    "Tap to review this reminder.",
                )
                else -> ReminderContent(
                    "No active reminders",
                    "Add a reminder",
                    "Tap to set one up.",
                )
            }
        }

        val reminder = nextReminder!!
        val days = localDayDifference(now, reminderAt!!)
        val relative = when (days) {
            0 -> "Today"
            1 -> "Tomorrow"
            else -> formatWeekday(reminderAt!!)
        }
        val interval = intervalLabel(reminder.optLong("intervalMinutes", 0))
        val endDate = (reminder.opt("endDate") as? String)
            ?.let(::formatDateIdentifier)
            ?.let { " · Ends $it" }
            .orEmpty()
        return ReminderContent(
            title = reminder.optString("title", "Reminder").ifBlank { "Reminder" },
            time = formatTime(reminderAt!!),
            detail = "$relative · Every $interval$endDate",
        )
    }

    private fun buildEventContent(context: Context): EventContent {
        val now = System.currentTimeMillis()
        val events = readSchedule(context).optJSONArray("events") ?: JSONArray()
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
            return EventContent("Add a date", "No upcoming dates", "Tap to create one.")
        }

        val event = nextEvent!!
        val allDay = event.optBoolean("allDay", false)
        val days = localDayDifference(now, eventAt!!)
        val countdown = when {
            days == 0 -> "Today"
            days == 1 -> "1 day"
            else -> "$days days"
        }
        val eventTitle = event.optString("title", "Upcoming date").ifBlank { "Upcoming date" }
        val date = formatShortDate(eventAt!!)
        val time = if (allDay) "All day" else formatTime(eventAt!!)
        return EventContent(
            countdown = countdown,
            title = if (allDay && days == 0) eventTitle else "until $eventTitle",
            detail = if (days == 0) {
                if (allDay) "Today · All day" else "Today · $time"
            } else {
                "$date · $time"
            },
            todayAt = eventAt!!.takeIf { !allDay && days == 0 && it > now },
        )
    }

    private fun buildCombined(
        context: Context,
        layout: Int,
        reminder: ReminderContent,
        event: EventContent,
        compact: Boolean = false,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.combined_reminder_time, reminder.time)
        views.setTextViewText(R.id.combined_reminder_title, reminder.title)
        views.setTextViewText(R.id.combined_reminder_detail, reminder.detail)
        views.setTextViewText(R.id.combined_event_countdown, event.countdown)
        views.setTextViewText(R.id.combined_event_title, event.title)
        views.setTextViewText(R.id.combined_event_detail, event.detail)
        setTodayCountdown(views, R.id.combined_event_countdown, R.id.combined_event_today_countdown, event.todayAt)
        if (compact) {
            views.setViewVisibility(R.id.combined_reminder_detail, android.view.View.GONE)
            views.setViewVisibility(R.id.combined_event_detail, android.view.View.GONE)
        }
        setTap(context, views, R.id.widget_root)
        return views
    }

    private fun buildNextReminder(context: Context, layout: Int, content: ReminderContent): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.next_reminder_time, content.time)
        views.setTextViewText(R.id.next_reminder_title, content.title)
        views.setTextViewText(R.id.next_reminder_detail, content.detail)
        setTap(context, views, R.id.widget_root)
        return views
    }

    private fun buildEvent(context: Context, layout: Int, content: EventContent): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.event_countdown, content.countdown)
        views.setTextViewText(R.id.event_title, content.title)
        views.setTextViewText(R.id.event_detail, content.detail)
        setTodayCountdown(views, R.id.event_countdown, R.id.event_today_countdown, content.todayAt)
        setTap(context, views, R.id.widget_root)
        return views
    }

    private fun setTodayCountdown(views: RemoteViews, textId: Int, chronometerId: Int, target: Long?) {
        val now = System.currentTimeMillis()
        if (target != null && target > now) {
            views.setViewVisibility(textId, android.view.View.GONE)
            views.setViewVisibility(chronometerId, android.view.View.VISIBLE)
            val base = android.os.SystemClock.elapsedRealtime() + (target - now)
            views.setChronometer(chronometerId, base, "%s", true)
            if (Build.VERSION.SDK_INT >= 24) views.setChronometerCountDown(chronometerId, true)
        } else {
            views.setViewVisibility(chronometerId, android.view.View.GONE)
            views.setViewVisibility(textId, android.view.View.VISIBLE)
        }
    }

    private fun setTap(context: Context, views: RemoteViews, rootId: Int) {
        context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            val intent = PendingIntent.getActivity(
                context,
                LAUNCH_REQUEST,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0,
            )
            views.setOnClickPendingIntent(rootId, intent)
        }
    }

    private fun combinedLayout(options: Bundle?): Int {
        val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 120) ?: 120
        val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
        return when {
            width >= 240 && height >= 180 -> reminderExpanded
            width >= 240 -> reminderWide
            height >= 220 -> reminderTall
            else -> reminderCompact
        }
    }

    private fun nextReminderLayout(options: Bundle?): Int {
        val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 120) ?: 120
        val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
        return when {
            width >= 240 && height >= 180 -> nextReminderExpanded
            width >= 240 -> nextReminderWide
            height >= 220 -> nextReminderTall
            else -> nextReminderCompact
        }
    }

    private fun eventLayout(options: Bundle?): Int {
        val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 120) ?: 120
        val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
        return when {
            width >= 240 && height >= 180 -> eventExpanded
            width >= 240 -> eventWide
            height >= 220 -> eventTall
            else -> eventCompact
        }
    }

    private fun readSchedule(context: Context): JSONObject = try {
        JSONObject(ScheduleStore.load(context))
    } catch (_: Exception) {
        JSONObject()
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
        val events = readSchedule(context).optJSONArray("events") ?: JSONArray()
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
            data = Uri.parse(dataUri)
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
            data = Uri.parse(dataUri)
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

    private fun formatTime(at: Long): String = SimpleDateFormat("h:mm a", Locale.getDefault()).format(Date(at))
    private fun formatWeekday(at: Long): String = SimpleDateFormat("EEE", Locale.getDefault()).format(Date(at))
    private fun formatShortDate(at: Long): String = SimpleDateFormat("MMM d", Locale.getDefault()).format(Date(at))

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

class WidgetRefreshReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = WidgetContent.updateAll(context)
}
