package dev.giann.remind_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.widget.Toast
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.Locale
import java.util.TimeZone
import kotlin.math.max

internal object ScheduleStore {
    private data class AlarmSpec(val key: String, val at: Long, val exact: Boolean)

    private const val PREFS = "remind_me_store"
    private const val SCHEDULE = "schedule_json"
    private const val KEYS = "scheduled_keys"
    private const val SNOOZES = "snoozes_json"
    private const val ACTIVE = "active_alarms_json"
    private const val FALLBACK = "fallback_alarms_json"

    fun load(context: Context): String = preferences(context).getString(SCHEDULE, emptySchedule()) ?: emptySchedule()

    @Synchronized
    fun save(context: Context, raw: String): Map<String, Any> {
        val checked = try {
            if (raw.length > 1_000_000) throw IllegalArgumentException("Schedule data is too large")
            JSONObject(raw).apply(::validateSchedule).toString()
        } catch (_: Exception) {
            return mapOf("ok" to false, "error" to "Invalid schedule data", "exactDeniedIds" to emptyList<String>())
        }
        preferences(context).edit().putString(SCHEDULE, checked).apply()
        return sync(context)
    }

    @Synchronized
    fun sync(context: Context): Map<String, Any> {
        val prefs = preferences(context)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val priorKeys = readStringArray(prefs.getString(KEYS, "[]"))
        priorKeys.forEach { cancel(context, it) }

        val schedule = try { JSONObject(load(context)) } catch (_: Exception) { JSONObject(emptySchedule()) }
        val reminders = schedule.optJSONArray("reminders") ?: JSONArray()
        val events = schedule.optJSONArray("events") ?: JSONArray()
        val denied = mutableListOf<String>()
        val nextKeys = mutableListOf<String>()
        val planned = mutableListOf<AlarmSpec>()
        val now = System.currentTimeMillis()
        reconcileActiveAlarms(context, schedule, now)
        val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
        val reminderIds = mutableSetOf<String>()

        for (index in 0 until reminders.length()) {
            val item = reminders.optJSONObject(index) ?: continue
            val id = item.optString("id").takeIf { it.isNotBlank() } ?: continue
            reminderIds.add(id)
            if (!item.optBoolean("active", true)) continue
            val nextAt = nextReminderAt(item, now) ?: continue
            val exact = item.optBoolean("exact", false)
            if (exact && !exactAllowed) {
                denied.add(id)
                continue
            }
            planned.add(AlarmSpec("reminder:$id", nextAt, exact))
            nextKeys.add("reminder:$id")
        }

        for (index in 0 until events.length()) {
            val item = events.optJSONObject(index) ?: continue
            val id = item.optString("id").takeIf { it.isNotBlank() } ?: continue
            val advanceMinutes = item.optInt("advanceMinutes", 0)
            if (advanceMinutes <= 0) continue
            val occurrence = nextEventAt(item, now) ?: continue
            val alertAt = occurrence - advanceMinutes * 60_000L
            if (alertAt <= now) continue
            val exact = item.optBoolean("exact", false)
            if (exact && !exactAllowed) {
                denied.add("event:$id")
                continue
            }
            planned.add(AlarmSpec("event:$id", alertAt, exact))
            nextKeys.add("event:$id")
        }

        val snoozes = readJsonObject(prefs.getString(SNOOZES, "{}"))
        val iterator = snoozes.keys()
        while (iterator.hasNext()) {
            val id = iterator.next()
            val reminder = (0 until reminders.length()).asSequence()
                .mapNotNull { reminders.optJSONObject(it) }
                .firstOrNull { it.optString("id") == id && it.optBoolean("active", true) }
            if (reminder == null) {
                iterator.remove()
                continue
            }
            val at = snoozes.optLong(id, 0)
            if (at <= now || !isWithinEndDate(reminder, at)) {
                iterator.remove()
                continue
            }
            val exact = reminder.optBoolean("exact", false)
            if (exact && !exactAllowed) {
                denied.add(id)
                continue
            }
            planned.add(AlarmSpec("snooze:$id", at, exact))
            nextKeys.add("snooze:$id")
        }
        prefs.edit()
            .putString(KEYS, JSONArray(nextKeys).toString())
            .putString(SNOOZES, snoozes.toString())
            .apply()
        val scheduledKeys = mutableListOf<String>()
        planned.forEach { spec ->
            if (schedule(context, spec.key, spec.at, spec.exact)) {
                scheduledKeys.add(spec.key)
            } else if (spec.exact) {
                denied.add(spec.key.substringAfter(':'))
            }
        }
        prefs.edit().putString(KEYS, JSONArray(scheduledKeys).toString()).apply()
        updateWidget(context)
        return mapOf(
            "ok" to true,
            "exactAllowed" to exactAllowed,
            "notificationsAllowed" to notificationsAllowed(context),
            "exactDeniedIds" to denied,
            "scheduledCount" to scheduledKeys.size,
            "reminderCount" to reminderIds.size
        )
    }

    fun permissionState(context: Context): Map<String, Boolean> {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return mapOf(
            "notifications" to notificationsAllowed(context),
            "exactAlarms" to (Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms())
        )
    }

    fun activeAlarms(context: Context): List<Map<String, String>> {
        val active = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        val fallback = readJsonObject(preferences(context).getString(FALLBACK, "{}"))
        val result = mutableListOf<Map<String, String>>()
        val ids = active.keys()
        while (ids.hasNext()) {
            val id = ids.next()
            result.add(mapOf("id" to id, "title" to active.optString(id)))
        }
        val fallbackIds = fallback.keys()
        while (fallbackIds.hasNext()) {
            val id = fallbackIds.next()
            if (active.has(id)) continue
            result.add(mapOf("id" to id, "title" to fallback.optString(id)))
        }
        return result
    }

    @Synchronized
    fun handleDelivery(context: Context, key: String) {
        val parts = key.split(":", limit = 2)
        if (parts.size != 2) return
        val (kind, id) = parts
        val schedule = try { JSONObject(load(context)) } catch (_: Exception) { JSONObject(emptySchedule()) }
        when (kind) {
            "reminder", "snooze" -> {
                val reminder = find(schedule.optJSONArray("reminders"), id) ?: run {
                    sync(context)
                    return
                }
                val deliveredAt = System.currentTimeMillis()
                if (!reminder.optBoolean("active", true) ||
                    !isWithinWindow(reminder, deliveredAt) ||
                    !isWithinEndDate(reminder, deliveredAt)) {
                    if (kind == "snooze") removeSnooze(context, id)
                    sync(context)
                    return
                }
                val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                if (reminder.optBoolean("exact", false) && Build.VERSION.SDK_INT >= 31 && !alarmManager.canScheduleExactAlarms()) {
                    if (kind == "snooze") removeSnooze(context, id)
                    sync(context)
                    return
                }
                if (kind == "snooze") removeSnooze(context, id)
                deliverReminder(context, reminder)
            }
            "event" -> {
                val event = find(schedule.optJSONArray("events"), id) ?: run {
                    sync(context)
                    return
                }
                if (event.optInt("advanceMinutes", 0) <= 0) {
                    sync(context)
                    return
                }
                deliverEventAdvance(context, event)
            }
        }
        sync(context)
    }

    @Synchronized
    fun action(context: Context, id: String, snooze: Boolean): Boolean {
        val schedule = try { JSONObject(load(context)) } catch (_: Exception) { JSONObject(emptySchedule()) }
        val reminder = find(schedule.optJSONArray("reminders"), id)
        val canSnooze = snooze && reminder != null &&
            reminder.optBoolean("active", true) &&
            isWithinEndDate(reminder, System.currentTimeMillis())
        if (canSnooze && reminder != null) {
            val exact = reminder.optBoolean("exact", false)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
            if (exact && !exactAllowed) {
                Toast.makeText(context, "Exact alarm access is required to snooze this reminder.", Toast.LENGTH_LONG).show()
                return false
            }
            val snoozes = readJsonObject(preferences(context).getString(SNOOZES, "{}"))
            snoozes.put(id, System.currentTimeMillis() + 10 * 60_000L)
            preferences(context).edit().putString(SNOOZES, snoozes.toString()).apply()
        } else {
            removeSnooze(context, id)
        }
        stopActiveAlarm(context, id, clearSnooze = !canSnooze)
        sync(context)
        return true
    }

    @Synchronized
    fun stopAll(context: Context) {
        val activeAudio = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        val fallback = readJsonObject(preferences(context).getString(FALLBACK, "{}"))
        fallback.keys().asSequence().forEach { (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(it.hashCode()) }
        preferences(context).edit().putString(ACTIVE, "{}").putString(FALLBACK, "{}").putString(SNOOZES, "{}").apply()
        if (activeAudio.length() > 0) context.startForegroundServiceCompat(Intent(context, AlarmAudioService::class.java).apply {
            action = AlarmAudioService.ACTION_STOP_ALL
        })
        sync(context)
    }

    @Synchronized
    fun onBoot(context: Context) {
        preferences(context).edit().putString(ACTIVE, "{}").putString(FALLBACK, "{}").apply()
        sync(context)
    }

    private fun reconcileActiveAlarms(context: Context, schedule: JSONObject, now: Long) {
        val active = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        val fallback = readJsonObject(preferences(context).getString(FALLBACK, "{}"))
        val ids = (active.keys().asSequence() + fallback.keys().asSequence()).toSet()
        for (id in ids) {
            val reminder = find(schedule.optJSONArray("reminders"), id)
            if (reminder == null || !reminder.optBoolean("active", true) ||
                reminder.optString("mode", "notification") != "alarm" ||
                !isWithinEndDate(reminder, now)) {
                stopActiveAlarm(context, id)
            }
        }
    }

    private fun stopActiveAlarm(context: Context, id: String, clearSnooze: Boolean = true) {
        val prefs = preferences(context)
        val active = readJsonObject(prefs.getString(ACTIVE, "{}"))
        val fallback = readJsonObject(prefs.getString(FALLBACK, "{}"))
        val wasActive = active.has(id)
        active.remove(id)
        fallback.remove(id)
        val edit = prefs.edit()
            .putString(ACTIVE, active.toString())
            .putString(FALLBACK, fallback.toString())
        if (clearSnooze) {
            val snoozes = readJsonObject(prefs.getString(SNOOZES, "{}"))
            snoozes.remove(id)
            edit.putString(SNOOZES, snoozes.toString())
        }
        edit.apply()
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(id.hashCode())
        if (wasActive) {
            try {
                context.startForegroundServiceCompat(
                    Intent(context, AlarmAudioService::class.java).apply {
                        action = AlarmAudioService.ACTION_STOP
                        putExtra("id", id)
                    },
                )
            } catch (_: Exception) {
                context.stopService(Intent(context, AlarmAudioService::class.java))
            }
        }
    }

    fun updateWidget(context: Context) = ReminderWidgetProvider.updateAll(context)

    fun emptySchedule() = """{"version":1,"reminders":[],"events":[]}"""

    fun readJsonObject(raw: String?): JSONObject = try { JSONObject(raw ?: "{}") } catch (_: Exception) { JSONObject() }

    private fun schedule(context: Context, key: String, at: Long, exact: Boolean): Boolean {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (exact && Build.VERSION.SDK_INT >= 31 && !manager.canScheduleExactAlarms()) return false
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            data = Uri.parse("remindme://$key")
            putExtra("key", key)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        val pending = PendingIntent.getBroadcast(context, key.hashCode(), intent, flags)
        return try {
            if (exact) {
                if (Build.VERSION.SDK_INT >= 23) manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
                else manager.setExact(AlarmManager.RTC_WAKEUP, at, pending)
            } else {
                if (Build.VERSION.SDK_INT >= 23) manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
                else manager.set(AlarmManager.RTC_WAKEUP, at, pending)
            }
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun cancel(context: Context, key: String) {
        val intent = Intent(context, ReminderReceiver::class.java).apply { data = Uri.parse("remindme://$key") }
        val flags = PendingIntent.FLAG_NO_CREATE or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        PendingIntent.getBroadcast(context, key.hashCode(), intent, flags)?.let { pending ->
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pending)
            pending.cancel()
        }
    }

    internal fun nextReminderAt(item: JSONObject, now: Long): Long? {
        val start = item.optLong("startAt", 0)
        val interval = item.optLong("intervalMinutes", 0) * 60_000L
        if (start <= 0 || interval <= 0 || !hasValidEndDate(item, start)) return null
        val index = if (now < start) 0L else (now - start) / interval + 1L
        var candidate = start + index * interval
        if (!isWithinEndDate(item, candidate)) return null
        val activeHours = item.optBoolean("activeHours", false)
        if (!activeHours) return candidate
        val from = item.optInt("windowStartMinute", 0).coerceIn(0, 1439)
        val until = item.optInt("windowEndMinute", 1439).coerceIn(0, 1439)
        if (from == until) return null
        var currentIndex = index
        repeat(3660) {
            if (!isWithinEndDate(item, candidate)) return null
            val local = Calendar.getInstance().apply { timeInMillis = candidate }
            val minute = local.get(Calendar.HOUR_OF_DAY) * 60 + local.get(Calendar.MINUTE)
            val inside = if (from < until) minute >= from && minute < until else minute >= from || minute < until
            if (inside) return candidate
            val nextWindowIsToday = if (from < until) minute < from else minute >= until && minute < from
            val windowStart = Calendar.getInstance().apply {
                timeInMillis = candidate
                set(Calendar.HOUR_OF_DAY, from / 60)
                set(Calendar.MINUTE, from % 60)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
                if (!nextWindowIsToday) add(Calendar.DAY_OF_YEAR, 1)
            }.timeInMillis
            val delta = windowStart - start
            val firstIndex = if (delta <= 0) 0L else (delta + interval - 1) / interval
            currentIndex = max(currentIndex + 1, firstIndex)
            candidate = start + currentIndex * interval
        }
        return null
    }

    private fun hasValidEndDate(item: JSONObject, startAt: Long): Boolean {
        val raw = item.opt("endDate")
        if (raw == null || raw == JSONObject.NULL) return true
        val endDate = raw as? String ?: return false
        return isValidLocalDateIdentifier(endDate) && endDate >= localDateIdentifier(startAt)
    }

    private fun isWithinEndDate(item: JSONObject, at: Long): Boolean {
        val startAt = item.optLong("startAt", 0)
        if (startAt <= 0 || !hasValidEndDate(item, startAt)) return false
        val endDate = item.opt("endDate") as? String ?: return true
        return localDateIdentifier(at) <= endDate
    }

    private fun localDateIdentifier(at: Long): String {
        val calendar = Calendar.getInstance().apply { timeInMillis = at }
        return String.format(
            Locale.ROOT,
            "%04d-%02d-%02d",
            calendar.get(Calendar.YEAR),
            calendar.get(Calendar.MONTH) + 1,
            calendar.get(Calendar.DAY_OF_MONTH),
        )
    }

    private fun isValidLocalDateIdentifier(value: String): Boolean {
        if (!value.matches(Regex("\\d{4}-\\d{2}-\\d{2}"))) return false
        val year = value.substring(0, 4).toIntOrNull() ?: return false
        val month = value.substring(5, 7).toIntOrNull() ?: return false
        val day = value.substring(8, 10).toIntOrNull() ?: return false
        if (year !in 1..9999) return false
        val calendar = GregorianCalendar(TimeZone.getTimeZone("UTC"), Locale.ROOT).apply {
            isLenient = false
            clear()
            set(year, month - 1, day, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        return try {
            calendar.timeInMillis
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun isWithinWindow(item: JSONObject, at: Long): Boolean {
        if (!item.optBoolean("activeHours", false)) return true
        val from = item.optInt("windowStartMinute", 0).coerceIn(0, 1439)
        val until = item.optInt("windowEndMinute", 1439).coerceIn(0, 1439)
        if (from == until) return false
        val minute = Calendar.getInstance().apply { timeInMillis = at }
            .let { it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE) }
        return if (from < until) minute >= from && minute < until else minute >= from || minute < until
    }

    internal fun nextEventAt(event: JSONObject, now: Long): Long? {
        val anchor = eventAnchor(event)
        if (anchor <= 0) return null
        val type = event.optString("type", "once")
        val allDay = event.optBoolean("allDay", false)
        val todayStart = Calendar.getInstance().apply {
            timeInMillis = now
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
        val original = Calendar.getInstance().apply { timeInMillis = anchor }
        if (type == "once") {
            if (!allDay) return if (anchor > now) anchor else null
            val date = Calendar.getInstance().apply {
                timeInMillis = anchor
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            return if (date >= todayStart) date else null
        }
        val today = Calendar.getInstance().apply { timeInMillis = now }
        val anchorDay = original.get(Calendar.DAY_OF_MONTH)
        val hour = original.get(Calendar.HOUR_OF_DAY)
        val minute = original.get(Calendar.MINUTE)
        val year = today.get(Calendar.YEAR)
        val month = today.get(Calendar.MONTH)
        for (offset in 0..2400) {
            val targetYear: Int
            val targetMonth: Int
            if (type == "monthly") {
                val rolling = Calendar.getInstance().apply { clear(); set(year, month + offset, 1) }
                targetYear = rolling.get(Calendar.YEAR)
                targetMonth = rolling.get(Calendar.MONTH)
            } else {
                targetYear = year + offset
                targetMonth = original.get(Calendar.MONTH)
            }
            if (targetYear < original.get(Calendar.YEAR) ||
                (targetYear == original.get(Calendar.YEAR) && targetMonth < original.get(Calendar.MONTH))) continue
            val result = Calendar.getInstance().apply {
                clear()
                set(Calendar.YEAR, targetYear)
                set(Calendar.MONTH, targetMonth)
                set(Calendar.DAY_OF_MONTH, minOf(anchorDay, getActualMaximum(Calendar.DAY_OF_MONTH)))
                set(Calendar.HOUR_OF_DAY, if (allDay) 0 else hour)
                set(Calendar.MINUTE, if (allDay) 0 else minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            if (if (allDay) result >= todayStart else result > now) return result
        }
        return null
    }

    private fun eventAnchor(event: JSONObject): Long {
        val wallTime = event.optString("wallTime")
        if (wallTime.matches(Regex("\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}"))) {
            try {
                val parser = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.ROOT).apply { isLenient = false }
                parser.parse(wallTime)?.let { return it.time }
            } catch (_: Exception) { }
        }
        return event.optLong("dateAt", 0)
    }

    private fun find(array: JSONArray?, id: String): JSONObject? = array?.let {
        for (index in 0 until it.length()) {
            val item = it.optJSONObject(index)
            if (item?.optString("id") == id) return item
        }
        null
    }

    private fun deliverReminder(context: Context, reminder: JSONObject) {
        val id = reminder.optString("id")
        val title = reminder.optString("title", "Reminder")
        val mode = reminder.optString("mode", "notification")
        ensureChannels(context)
        var audioStarted = false
        if (mode == "alarm") {
            val exact = reminder.optBoolean("exact", false)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
            val backgroundStartAllowed = Build.VERSION.SDK_INT < 31 || (exact && exactAllowed)
            if (backgroundStartAllowed) {
                try {
                    context.startForegroundServiceCompat(Intent(context, AlarmAudioService::class.java).apply {
                        action = AlarmAudioService.ACTION_START
                        putExtra("id", id)
                        putExtra("title", title)
                    })
                    audioStarted = true
                } catch (_: Exception) {
                    audioStarted = false
                }
            }
            setFallbackAlarm(context, id, title, !audioStarted)
        }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            PendingIntent.getActivity(context, id.hashCode(), launch, PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        }
        val channel = when {
            mode != "alarm" -> CHANNEL_REMINDERS
            audioStarted -> CHANNEL_ALARM_CONTROLS
            else -> CHANNEL_ALARM
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(context, channel)
            else android.app.Notification.Builder(context).setPriority(
                if (mode == "alarm") android.app.Notification.PRIORITY_HIGH else android.app.Notification.PRIORITY_DEFAULT
            )
        val text = when {
            mode != "alarm" -> "It's time for your reminder"
            audioStarted -> "Ringing until you dismiss or snooze"
            else -> "Alarm alert · ongoing audio could not start on this device"
        }
        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(text)
            .setCategory(if (mode == "alarm") android.app.Notification.CATEGORY_ALARM else android.app.Notification.CATEGORY_REMINDER)
            .setAutoCancel(mode != "alarm")
            .setContentIntent(open)
        builder.addAction(android.app.Notification.Action.Builder(null, "Snooze 10 min", actionIntent(context, "snooze", id)).build())
        builder.addAction(android.app.Notification.Action.Builder(null, "Dismiss", actionIntent(context, "dismiss", id)).build())
        if (mode == "alarm") builder.setOngoing(true)
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id.hashCode(), builder.build())
    }

    private fun deliverEventAdvance(context: Context, event: JSONObject) {
        ensureChannels(context)
        val id = "event:${event.optString("id")}".hashCode()
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            PendingIntent.getActivity(context, id, launch, PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        }
        val notification = android.app.Notification.Builder(context, CHANNEL_REMINDERS)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(event.optString("title", "Upcoming date"))
            .setContentText("Coming up soon")
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(android.app.Notification.CATEGORY_EVENT)
            .build()
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id, notification)
    }

    private fun actionIntent(context: Context, action: String, id: String): PendingIntent {
        val intent = Intent(context, AlarmActionReceiver::class.java).apply {
            data = Uri.parse("remindme://$action/$id")
            putExtra("action", action)
            putExtra("id", id)
        }
        return PendingIntent.getBroadcast(context, "$action:$id".hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
    }

    private fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(NotificationChannel(CHANNEL_REMINDERS, "Reminders", NotificationManager.IMPORTANCE_DEFAULT))
            manager.createNotificationChannel(NotificationChannel(CHANNEL_ALARM, "Alarm alerts", NotificationManager.IMPORTANCE_HIGH).apply {
                setSound(android.media.RingtoneManager.getDefaultUri(android.media.RingtoneManager.TYPE_ALARM), android.media.AudioAttributes.Builder()
                    .setUsage(android.media.AudioAttributes.USAGE_ALARM)
                    .setContentType(android.media.AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build())
                description = "Audible alerts when looping alarm audio is unavailable"
            })
            manager.createNotificationChannel(NotificationChannel(CHANNEL_ALARM_CONTROLS, "Alarm controls", NotificationManager.IMPORTANCE_LOW).apply {
                setSound(null, null)
                description = "Snooze and dismiss controls while an alarm rings"
            })
            manager.createNotificationChannel(NotificationChannel(CHANNEL_FOREGROUND, "Active alarms", NotificationManager.IMPORTANCE_LOW).apply {
                setSound(null, null)
            })
        }
    }

    private fun notificationsAllowed(context: Context): Boolean =
        (Build.VERSION.SDK_INT < 33 || context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED) &&
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled()

    private fun removeSnooze(context: Context, id: String) {
        val snoozes = readJsonObject(preferences(context).getString(SNOOZES, "{}"))
        snoozes.remove(id)
        preferences(context).edit().putString(SNOOZES, snoozes.toString()).apply()
    }

    private fun setFallbackAlarm(context: Context, id: String, title: String, fallback: Boolean) {
        val values = readJsonObject(preferences(context).getString(FALLBACK, "{}"))
        if (fallback) values.put(id, title) else values.remove(id)
        preferences(context).edit().putString(FALLBACK, values.toString()).apply()
    }

    private fun preferences(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
    private fun readStringArray(raw: String?): List<String> = try {
        val json = JSONArray(raw ?: "[]")
        (0 until json.length()).mapNotNull { json.optString(it).takeIf(String::isNotBlank) }
    } catch (_: Exception) { emptyList() }

    private fun validateSchedule(schedule: JSONObject) {
        val reminders = schedule.optJSONArray("reminders") ?: throw IllegalArgumentException("Missing reminders")
        val events = schedule.optJSONArray("events") ?: throw IllegalArgumentException("Missing events")
        if (reminders.length() > 500 || events.length() > 1000) throw IllegalArgumentException("Too many items")
        val ids = mutableSetOf<String>()
        for (index in 0 until reminders.length()) {
            val item = reminders.optJSONObject(index) ?: throw IllegalArgumentException("Invalid reminder")
            val id = item.optString("id")
            val title = item.optString("title").trim()
            if (id.isBlank() || id.length > 100 || !ids.add(id) || title.isEmpty() || title.length > 80) {
                throw IllegalArgumentException("Invalid reminder details")
            }
            if (item.optLong("startAt", 0) <= 0 || item.optInt("intervalMinutes", 0) !in 5..525_600) {
                throw IllegalArgumentException("Invalid reminder timing")
            }
            if (!hasValidEndDate(item, item.optLong("startAt", 0))) {
                throw IllegalArgumentException("Invalid reminder end date")
            }
            if (item.optString("mode", "notification") !in setOf("notification", "alarm")) {
                throw IllegalArgumentException("Invalid delivery mode")
            }
            if (item.optBoolean("activeHours", false) &&
                item.optInt("windowStartMinute", -1) !in 0..1439 ||
                item.optBoolean("activeHours", false) && item.optInt("windowEndMinute", -1) !in 0..1439 ||
                item.optBoolean("activeHours", false) && item.optInt("windowStartMinute", -1) == item.optInt("windowEndMinute", -1)) {
                throw IllegalArgumentException("Invalid active-hours window")
            }
        }
        for (index in 0 until events.length()) {
            val item = events.optJSONObject(index) ?: throw IllegalArgumentException("Invalid event")
            val id = item.optString("id")
            val title = item.optString("title").trim()
            if (id.isBlank() || id.length > 100 || !ids.add(id) || title.isEmpty() || title.length > 80) {
                throw IllegalArgumentException("Invalid event details")
            }
            if (item.optString("type", "once") !in setOf("once", "monthly", "yearly") ||
                eventAnchor(item) <= 0 || item.optInt("advanceMinutes", 0) !in 0..525_600) {
                throw IllegalArgumentException("Invalid event timing")
            }
        }
    }

    private const val CHANNEL_REMINDERS = "reminders"
    private const val CHANNEL_ALARM = "alarm_alerts"
    private const val CHANNEL_ALARM_CONTROLS = "alarm_controls"
    private const val CHANNEL_FOREGROUND = "active_alarms"
}

private fun Context.startForegroundServiceCompat(intent: Intent) {
    if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
}

class ReminderReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val key = intent.getStringExtra("key") ?: ""
        Thread {
            try { ScheduleStore.handleDelivery(context, key) } finally { pending.finish() }
        }.start()
    }
}

class AlarmActionReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        when (intent.getStringExtra("action")) {
            "snooze" -> ScheduleStore.action(context, id, true)
            "dismiss" -> ScheduleStore.action(context, id, false)
            "dismiss_all" -> ScheduleStore.stopAll(context)
        }
    }
}

class ReminderRescheduleReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        Thread {
            try {
                if (intent.action == android.content.Intent.ACTION_BOOT_COMPLETED) ScheduleStore.onBoot(context)
                else ScheduleStore.sync(context)
            } finally { pending.finish() }
        }.start()
    }
}
