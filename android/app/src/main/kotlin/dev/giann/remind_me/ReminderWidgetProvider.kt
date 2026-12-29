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
import android.graphics.Typeface
import android.text.SpannableString
import android.text.Spanned
import android.text.format.DateFormat
import android.text.style.RelativeSizeSpan
import android.text.style.StyleSpan
import android.text.style.TypefaceSpan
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
    private val reminderStandard = R.layout.reminder_widget_standard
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
        val relative: String,
        val detail: String,
    )

    private data class EmptyContent(
        val label: String,
        val title: String,
        val detail: String,
        val isReminder: Boolean,
        val general: Boolean = false,
    )

    private data class ReminderState(
        val content: ReminderContent?,
        val empty: EmptyContent,
    )

    private data class EventContent(
        val countdown: String,
        val title: String,
        val month: String,
        val day: String,
        val weekday: String,
        val time: String,
        val todayAt: Long? = null,
    )

    private enum class WidgetSize { COMPACT, STANDARD, TALL, WIDE, EXPANDED }

    private fun responsiveViews(
        options: Bundle?,
        combined: Boolean = false,
        build: (WidgetSize) -> RemoteViews,
    ): RemoteViews {
        if (Build.VERSION.SDK_INT >= 31) {
            return RemoteViews(
                linkedMapOf(
                    SizeF(120f, 110f) to build(WidgetSize.COMPACT),
                    (if (combined) SizeF(120f, 180f) else SizeF(120f, 240f)) to
                        build(if (combined) WidgetSize.STANDARD else WidgetSize.TALL),
                    *(if (combined) arrayOf(SizeF(120f, 240f) to build(WidgetSize.TALL)) else emptyArray()),
                    SizeF(240f, 110f) to build(WidgetSize.WIDE),
                    SizeF(240f, 180f) to build(WidgetSize.EXPANDED),
                ),
            )
        }
        val width = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 120) ?: 120
        val height = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
        val size = when {
            width >= 240 && height >= 180 -> WidgetSize.EXPANDED
            width >= 240 -> WidgetSize.WIDE
            combined && height >= 180 -> WidgetSize.STANDARD
            height >= 220 -> WidgetSize.TALL
            else -> WidgetSize.COMPACT
        }
        return build(size)
    }

    private fun reminderLayout(size: WidgetSize, combined: Boolean): Int = when (size) {
        WidgetSize.COMPACT -> if (combined) reminderCompact else nextReminderCompact
        WidgetSize.STANDARD -> if (combined) reminderStandard else nextReminderCompact
        WidgetSize.TALL -> if (combined) reminderTall else nextReminderTall
        WidgetSize.WIDE -> if (combined) reminderWide else nextReminderWide
        WidgetSize.EXPANDED -> if (combined) reminderExpanded else nextReminderExpanded
    }

    private fun eventLayout(size: WidgetSize): Int = when (size) {
        WidgetSize.COMPACT -> eventCompact
        WidgetSize.STANDARD -> eventCompact
        WidgetSize.TALL -> eventTall
        WidgetSize.WIDE -> eventWide
        WidgetSize.EXPANDED -> eventExpanded
    }

    fun combinedViews(context: Context, options: Bundle?): RemoteViews {
        val reminder = buildReminderState(context)
        val event = buildEventContent(context)
        return responsiveViews(options, combined = true) { size ->
            when {
                reminder.content != null && event != null ->
                    buildCombined(context, reminderLayout(size, combined = true), reminder.content, event)
                event != null -> buildEvent(context, eventLayout(size), event)
                reminder.content != null ->
                    buildNextReminder(context, reminderLayout(size, combined = false), reminder.content)
                else -> buildEmpty(context, size, combinedEmpty(reminder.empty))
            }
        }
    }

    fun nextReminderViews(context: Context, options: Bundle?): RemoteViews {
        val reminder = buildReminderState(context)
        return responsiveViews(options) { size ->
            reminder.content?.let { buildNextReminder(context, reminderLayout(size, combined = false), it) }
                ?: buildEmpty(context, size, reminder.empty)
        }
    }

    fun eventViews(context: Context, options: Bundle?): RemoteViews {
        val event = buildEventContent(context)
        return responsiveViews(options) { size ->
            event?.let { buildEvent(context, eventLayout(size), it) }
                ?: buildEmpty(context, size, eventEmpty)
        }
    }

    private val eventEmpty = EmptyContent(
        "EVENT COUNTDOWN", "No upcoming dates", "Open the app to add a date.", false,
    )

    private fun combinedEmpty(reminderEmpty: EmptyContent): EmptyContent =
        if (reminderEmpty.general) {
            EmptyContent("AT A GLANCE", "Nothing upcoming", "Open the app to add a reminder or date.", false)
        } else {
            reminderEmpty
        }

    private fun buildEmpty(context: Context, size: WidgetSize, content: EmptyContent): RemoteViews {
        val layout = when (size) {
            WidgetSize.COMPACT -> R.layout.widget_empty_compact
            WidgetSize.WIDE -> R.layout.widget_empty_wide
            else -> R.layout.widget_empty
        }
        return RemoteViews(context.packageName, layout).apply {
            setTextViewText(R.id.widget_empty_label, content.label)
            setTextViewText(R.id.widget_empty_title, content.title)
            setTextViewText(R.id.widget_empty_detail, content.detail)
            setImageViewResource(
                R.id.widget_empty_icon,
                if (content.isReminder) R.drawable.widget_icon_clock else R.drawable.widget_icon_calendar,
            )
            setTap(context, this, R.id.widget_root)
        }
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

    private fun buildReminderState(context: Context): ReminderState {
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
            val empty = when {
                exactUnavailable -> EmptyContent(
                    "NEXT REMINDER", "Exact access needed", "Open the app to review alarm access.", true,
                )
                noWindowOccurrence -> EmptyContent(
                    "NEXT REMINDER", "No active occurrence", "Open the app to review active hours.", true,
                )
                noAlertsRemain -> EmptyContent(
                    "NEXT REMINDER", "No alerts remaining", "Open the app to review this reminder.", true,
                )
                else -> EmptyContent(
                    "NEXT REMINDER", "No active reminders", "Open the app to add a reminder.", true, general = true,
                )
            }
            return ReminderState(null, empty)
        }

        val reminder = nextReminder!!
        val days = localDayDifference(now, reminderAt!!)
        val relative = when (days) {
            0 -> if (Calendar.getInstance().apply { timeInMillis = reminderAt!! }
                    .get(Calendar.HOUR_OF_DAY) >= 18) "Tonight" else "Today"
            1 -> "Tomorrow"
            else -> formatWeekday(reminderAt!!)
        }
        val interval = intervalLabel(reminder.optLong("intervalMinutes", 0))
        val endDate = (reminder.opt("endDate") as? String)
            ?.let(::formatDateIdentifier)
            ?.let { " · Ends $it" }
            .orEmpty()
        val content = ReminderContent(
            title = reminder.optString("title", "Reminder").ifBlank { "Reminder" },
            time = formatTime(context, reminderAt!!),
            relative = relative,
            detail = "Every $interval$endDate",
        )
        return ReminderState(content, EmptyContent("NEXT REMINDER", "No active reminders", "Open the app to add a reminder.", true, general = true))
    }

    private fun buildEventContent(context: Context): EventContent? {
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
            return null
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
        val at = eventAt!!
        return EventContent(
            countdown = countdown,
            title = eventTitle,
            month = SimpleDateFormat("MMM", Locale.getDefault()).format(Date(at)).uppercase(Locale.getDefault()),
            day = SimpleDateFormat("dd", Locale.getDefault()).format(Date(at)),
            weekday = SimpleDateFormat("EEEE", Locale.getDefault()).format(Date(at)),
            time = if (allDay) "All day" else formatTime(context, at),
            todayAt = eventAt!!.takeIf { !allDay && days == 0 && it > now },
        )
    }

    private fun buildCombined(
        context: Context,
        layout: Int,
        reminder: ReminderContent,
        event: EventContent,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.combined_reminder_time, headline(reminder.time, isTime = true))
        views.setTextViewText(R.id.combined_reminder_title, reminder.title)
        views.setTextViewText(R.id.combined_event_countdown, headline(event.countdown))
        views.setTextViewText(R.id.combined_event_title, event.title)
        setTodayCountdown(views, R.id.combined_event_countdown, R.id.combined_event_today_countdown, event.todayAt)
        setTap(context, views, R.id.widget_root)
        return views
    }

    private fun buildNextReminder(context: Context, layout: Int, content: ReminderContent): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.next_reminder_time, headline(content.time, isTime = true))
        views.setTextViewText(R.id.next_reminder_relative, content.relative)
        views.setTextViewText(R.id.next_reminder_title, content.title)
        views.setTextViewText(R.id.next_reminder_detail, content.detail)
        setTap(context, views, R.id.widget_root)
        return views
    }

    private fun buildEvent(context: Context, layout: Int, content: EventContent): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        views.setTextViewText(R.id.event_countdown, headline(content.countdown))
        views.setTextViewText(R.id.event_title, content.title)
        views.setTextViewText(R.id.event_month, content.month)
        views.setTextViewText(R.id.event_day, content.day)
        views.setTextViewText(R.id.event_weekday, content.weekday)
        views.setTextViewText(R.id.event_detail, content.time)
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

    /** Keep the full spoken value while giving the number visual priority. */
    private fun headline(value: String, isTime: Boolean = false): CharSequence {
        val separator = value.indexOfFirst { it.isWhitespace() || it == '\u202f' || it == '\u00a0' }
        val numberEnd = if (separator > 0 && value.firstOrNull()?.isDigit() == true) separator else value.length
        return SpannableString(value).apply {
            if (numberEnd > 0) {
                val weight = if (isTime) StyleSpan(Typeface.BOLD) else TypefaceSpan("sans-serif-black")
                setSpan(weight, 0, numberEnd, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            if (numberEnd < length) {
                if (!isTime) setSpan(TypefaceSpan("sans-serif-medium"), numberEnd, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                setSpan(RelativeSizeSpan(if (isTime) 0.48f else 0.55f), numberEnd, length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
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
        val schedule = readSchedule(context)
        val events = schedule.optJSONArray("events") ?: JSONArray()
        val reminders = schedule.optJSONArray("reminders") ?: JSONArray()
        val exactAllowed = Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()
        var nextTransition: Long? = null
        fun consider(at: Long?) {
            if (at != null && (nextTransition == null || at < nextTransition!!)) nextTransition = at
        }
        for (index in 0 until events.length()) {
            val event = events.optJSONObject(index) ?: continue
            if (!event.optBoolean("allDay", false)) consider(ScheduleStore.nextEventAt(event, now))
        }
        for (index in 0 until reminders.length()) {
            val reminder = reminders.optJSONObject(index) ?: continue
            if (!reminder.optBoolean("active", true)) continue
            if (reminder.optBoolean("exact", false) && !exactAllowed) continue
            consider(ScheduleStore.nextReminderAt(reminder, now))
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
        minutes == 1440L -> "day"
        minutes >= 1440 && minutes % 1440 == 0L -> "${minutes / 1440} days"
        minutes >= 60 && minutes % 60 == 0L -> "${minutes / 60} hr"
        else -> "${minutes} min"
    }

    private fun formatTime(context: Context, at: Long): String = DateFormat.getTimeFormat(context).format(Date(at))
    private fun formatWeekday(at: Long): String = SimpleDateFormat("EEE", Locale.getDefault()).format(Date(at))

    private fun formatDateIdentifier(value: String): String = try {
        val date = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).apply { isLenient = false }
            .parse(value) ?: throw IllegalArgumentException("Invalid date")
        val locale = Locale.getDefault()
        val pattern = DateFormat.getBestDateTimePattern(locale, "MMMd")
        SimpleDateFormat(pattern, locale).format(date)
    } catch (_: Exception) {
        value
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
