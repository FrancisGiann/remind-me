package dev.giann.remind_me

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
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
    private data class AlarmSpec(
        val key: String,
        val at: Long,
        val exact: Boolean,
        val deliveryType: String,
    )

    private const val PREFS = "remind_me_store"
    private const val SCHEDULE = "schedule_json"
    private const val KEYS = "scheduled_keys"
    private const val SCHEDULED_TYPES = "scheduled_types_json"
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
        ensureChannels(context)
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
            planned.add(AlarmSpec("reminder:$id", nextAt, exact, reminderDeliveryType(item)))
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
            planned.add(AlarmSpec("event:$id", alertAt, exact, if (exact) TYPE_EXACT else TYPE_APPROXIMATE))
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
            planned.add(AlarmSpec("snooze:$id", at, exact, reminderDeliveryType(reminder)))
            nextKeys.add("snooze:$id")
        }
        prefs.edit()
            .putString(KEYS, JSONArray(nextKeys).toString())
            .putString(SNOOZES, snoozes.toString())
            .apply()
        val scheduledKeys = mutableListOf<String>()
        val scheduledTypes = JSONObject()
        planned.forEach { spec ->
            if (schedule(context, spec)) {
                scheduledKeys.add(spec.key)
                scheduledTypes.put(spec.key, spec.deliveryType)
            } else if (spec.exact) {
                denied.add(spec.key.substringAfter(':'))
            }
        }
        prefs.edit()
            .putString(KEYS, JSONArray(scheduledKeys).toString())
            .putString(SCHEDULED_TYPES, scheduledTypes.toString())
            .apply()
        updateWidget(context)
        return mapOf(
            "ok" to true,
            "exactAllowed" to exactAllowed,
            "notificationsAllowed" to notificationsAllowed(context),
            "notificationChannels" to notificationChannelState(context),
            "exactDeniedIds" to denied,
            "scheduledCount" to scheduledKeys.size,
            "reminderCount" to reminderIds.size
        )
    }

    fun permissionState(context: Context): Map<String, Boolean> {
        ensureChannels(context)
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return mapOf(
            "notifications" to notificationsAllowed(context),
            "exactAlarms" to (Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms())
        )
    }

    fun notificationChannelState(context: Context): Map<String, Map<String, Any>> {
        ensureChannels(context)
        val globallyEnabled = notificationsAllowed(context)
        if (Build.VERSION.SDK_INT < 26) {
            return mapOf(
                "reminders" to legacyChannelState(globallyEnabled),
                "alarmAlerts" to legacyChannelState(globallyEnabled),
                "alarmControls" to legacyChannelState(globallyEnabled),
            )
        }
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return mapOf(
            "reminders" to channelState(manager.getNotificationChannel(CHANNEL_REMINDERS), globallyEnabled),
            "alarmAlerts" to channelState(manager.getNotificationChannel(CHANNEL_ALARM), globallyEnabled),
            "alarmControls" to channelState(manager.getNotificationChannel(CHANNEL_ALARM_CONTROLS), globallyEnabled),
        )
    }

    @Synchronized
    fun activeAlarms(context: Context): List<Map<String, String>> {
        // A killed service cannot be ringing. Discard its persisted session on next access.
        if (!AlarmAudioService.isRunning()) clearRinging(context)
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
    fun handleDelivery(context: Context, key: String, scheduledTypeExtra: String? = null) {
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
                val savedType = readJsonObject(preferences(context).getString(SCHEDULED_TYPES, "{}"))
                    .optString(key)
                    .takeIf(String::isNotBlank)
                val type = scheduledTypeExtra?.takeIf(::isKnownDeliveryType)
                    ?: savedType?.takeIf(::isKnownDeliveryType)
                    ?: legacyDeliveryType(reminder)
                deliverReminder(context, reminder, type)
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
        AlarmAudioService.refresh()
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
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(id.hashCode())
        manager.cancel(controlTag(id), CONTROL_NOTIFICATION)
        if (wasActive) AlarmAudioService.refresh()
    }

    @Synchronized
    fun ringing(context: Context): Map<String, String> {
        val json = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        return json.keys().asSequence().associateWith { json.optString(it, "Reminder") }
    }

    @Synchronized
    fun addRinging(context: Context, id: String, title: String): Boolean {
        val reminder = find(readJsonObject(load(context)).optJSONArray("reminders"), id) ?: return false
        if (!reminder.optBoolean("active", true) || reminder.optString("mode") != "alarm") return false
        val json = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        json.put(id, title)
        val fallback = readJsonObject(preferences(context).getString(FALLBACK, "{}"))
        fallback.remove(id)
        preferences(context).edit().putString(ACTIVE, json.toString())
            .putString(FALLBACK, fallback.toString()).commit()
        return true
    }

    @Synchronized
    fun clearRinging(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ringing(context).keys.forEach { manager.cancel(controlTag(it), CONTROL_NOTIFICATION) }
        preferences(context).edit().putString(ACTIVE, "{}").commit()
    }

    @Synchronized
    fun endRinging(context: Context, id: String) {
        val json = readJsonObject(preferences(context).getString(ACTIVE, "{}"))
        json.remove(id)
        preferences(context).edit().putString(ACTIVE, json.toString()).commit()
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .cancel(controlTag(id), CONTROL_NOTIFICATION)
    }

    fun controlTag(id: String) = "ringing:$id"
    const val CONTROL_NOTIFICATION = 1

    fun updateWidget(context: Context) = WidgetContent.updateAll(context)

    fun emptySchedule() = """{"version":1,"reminders":[],"events":[]}"""

    fun readJsonObject(raw: String?): JSONObject = try { JSONObject(raw ?: "{}") } catch (_: Exception) { JSONObject() }

    private fun schedule(context: Context, spec: AlarmSpec): Boolean {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        if (spec.exact && Build.VERSION.SDK_INT >= 31 && !manager.canScheduleExactAlarms()) return false
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            data = Uri.parse("remindme://${spec.key}")
            putExtra("key", spec.key)
            putExtra("scheduled_type", spec.deliveryType)
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        val pending = PendingIntent.getBroadcast(context, spec.key.hashCode(), intent, flags)
        return try {
            when (spec.deliveryType) {
                TYPE_ALARM_CLOCK -> {
                    val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                        ?: return false
                    val showIntent = PendingIntent.getActivity(
                        context,
                        "alarm-clock:${spec.key}".hashCode(),
                        launch,
                        flags,
                    )
                    manager.setAlarmClock(AlarmManager.AlarmClockInfo(spec.at, showIntent), pending)
                }
                TYPE_EXACT -> {
                    if (Build.VERSION.SDK_INT >= 23) {
                        manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, spec.at, pending)
                    } else {
                        manager.setExact(AlarmManager.RTC_WAKEUP, spec.at, pending)
                    }
                }
                TYPE_APPROXIMATE -> {
                    if (Build.VERSION.SDK_INT >= 23) {
                        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, spec.at, pending)
                    } else {
                        manager.set(AlarmManager.RTC_WAKEUP, spec.at, pending)
                    }
                }
                else -> return false
            }
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun reminderDeliveryType(reminder: JSONObject): String = when {
        reminder.optBoolean("exact", false) && reminder.optString("mode") == "alarm" -> TYPE_ALARM_CLOCK
        reminder.optBoolean("exact", false) -> TYPE_EXACT
        else -> TYPE_APPROXIMATE
    }

    private fun legacyDeliveryType(reminder: JSONObject): String = reminderDeliveryType(reminder)

    private fun isKnownDeliveryType(value: String): Boolean =
        value == TYPE_APPROXIMATE || value == TYPE_EXACT || value == TYPE_ALARM_CLOCK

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

    private fun deliverReminder(context: Context, reminder: JSONObject, scheduledType: String) {
        val id = reminder.optString("id")
        val title = reminder.optString("title", "Reminder")
        val mode = reminder.optString("mode", "notification")
        ensureChannels(context)
        if (mode == "alarm") {
            if (QuietMode.isQuiet(context)) {
                postQuietAlarm(context, id, title)
                return
            }
            val exact = reminder.optBoolean("exact", false)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val exactAllowed = Build.VERSION.SDK_INT < 31 || alarmManager.canScheduleExactAlarms()
            val exactDelivery = scheduledType == TYPE_EXACT || scheduledType == TYPE_ALARM_CLOCK
            val backgroundStartAllowed = Build.VERSION.SDK_INT < 31 || (exact && exactAllowed && exactDelivery)
            if (backgroundStartAllowed) {
                try {
                    (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                        .cancel(id.hashCode())
                    context.startForegroundServiceCompat(Intent(context, AlarmAudioService::class.java).apply {
                        action = AlarmAudioService.ACTION_START
                        putExtra("id", id)
                        putExtra("title", title)
                        putExtra("scheduled_type", scheduledType)
                    })
                    return
                } catch (_: Exception) {
                    // The direct high-priority alarm notification is the recovery path.
                }
            }
            val reason = if (Build.VERSION.SDK_INT >= 31 && !exactDelivery) {
                "Approximate timing · one alert only. Enable exact access for continuous ringing."
            } else {
                "Short alert · continuous ringing could not start on this device."
            }
            postFallbackAlarm(context, id, title, reason)
            return
        }

        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            PendingIntent.getActivity(context, id.hashCode(), launch, PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        }
        val builder = notificationBuilder(context, CHANNEL_REMINDERS, android.app.Notification.PRIORITY_HIGH)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText("It's time for your reminder")
            .setCategory(android.app.Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(open)
        builder.addAction(android.app.Notification.Action.Builder(null, "Snooze 10 min", actionIntent(context, "snooze", id)).build())
        builder.addAction(android.app.Notification.Action.Builder(null, "Dismiss", actionIntent(context, "dismiss", id)).build())
        if (Build.VERSION.SDK_INT < 26) {
            builder.setDefaults(android.app.Notification.DEFAULT_SOUND or android.app.Notification.DEFAULT_VIBRATE)
        }
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id.hashCode(), builder.build())
    }

    internal fun controlsAvailable(context: Context): Boolean {
        if (!notificationsAllowed(context)) return false
        if (Build.VERSION.SDK_INT < 26) return true
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = manager.getNotificationChannel(CHANNEL_ALARM_CONTROLS) ?: return false
        if (channel.importance < NotificationManager.IMPORTANCE_LOW) return false
        if (Build.VERSION.SDK_INT >= 28 && channel.group != null &&
            manager.getNotificationChannelGroup(channel.group)?.isBlocked == true) return false
        return true
    }

    fun alarmScreenIntent(context: Context, id: String): PendingIntent =
        PendingIntent.getActivity(context, 0, Intent(context, RingingAlarmActivity::class.java).apply {
            data = Uri.Builder().scheme("remindme").authority("alarm").appendPath(id).build()
            putExtra("id", id)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun fullScreenAllowed(context: Context): Boolean =
        Build.VERSION.SDK_INT < 34 ||
            (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).canUseFullScreenIntent()

    /** Post exactly once per start. The service checks the system's active notifications before playing. */
    internal fun postRingingControls(context: Context, id: String, title: String): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!controlsAvailable(context)) return false
        val screen = alarmScreenIntent(context, id)
        val builder = notificationBuilder(context, CHANNEL_ALARM_CONTROLS, android.app.Notification.PRIORITY_HIGH)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText("Alarm ringing · snooze or dismiss")
            .setContentIntent(screen)
            .setCategory(android.app.Notification.CATEGORY_ALARM)
            .setVisibility(android.app.Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setDeleteIntent(actionIntent(context, "removed", id))
        if (fullScreenAllowed(context)) builder.setFullScreenIntent(screen, true)
        builder.addAction(android.app.Notification.Action.Builder(null, "Snooze 10 min", actionIntent(context, "snooze", id)).build())
        builder.addAction(android.app.Notification.Action.Builder(null, "Dismiss", actionIntent(context, "dismiss", id)).build())
        return try {
            manager.notify(controlTag(id), CONTROL_NOTIFICATION, builder.build())
            true
        } catch (_: Exception) { false }
    }

    fun controlPosted(context: Context, id: String): Boolean {
        if (!controlsAvailable(context)) return false
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return try {
            manager.activeNotifications.any { it.tag == controlTag(id) && it.id == CONTROL_NOTIFICATION }
        } catch (_: Exception) { false }
    }

    internal fun postQuietAlarm(context: Context, id: String, title: String) {
        ensureChannels(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = notificationBuilder(context, CHANNEL_QUIET, android.app.Notification.PRIORITY_LOW)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText("Alarm delivered quietly")
            .setCategory(android.app.Notification.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                PendingIntent.getActivity(context, id.hashCode(), it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            })
        if (Build.VERSION.SDK_INT >= 26) {
            builder.setGroup("quiet_alarms").setGroupAlertBehavior(android.app.Notification.GROUP_ALERT_SUMMARY)
        }
        builder.addAction(android.app.Notification.Action.Builder(null, "Snooze 10 min", actionIntent(context, "snooze", id)).build())
        builder.addAction(android.app.Notification.Action.Builder(null, "Dismiss", actionIntent(context, "dismiss", id)).build())
        try { manager.notify(id.hashCode(), builder.build()) } catch (_: SecurityException) { }
    }

    internal fun postFallbackAlarm(context: Context, id: String, title: String, reason: String) {
        ensureChannels(context)
        if (!notificationsAllowed(context)) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL ||
            QuietMode.isQuiet(context)) {
            postQuietAlarm(context, id, title)
            return
        }
        if (Build.VERSION.SDK_INT >= 26) {
            val channel = manager.getNotificationChannel(CHANNEL_ALARM) ?: return
            if (channel.importance < NotificationManager.IMPORTANCE_LOW) return
            if (Build.VERSION.SDK_INT >= 28 && channel.group != null &&
                manager.getNotificationChannelGroup(channel.group)?.isBlocked == true) return
        }
        manager.cancel(id.hashCode())
        val screen = alarmScreenIntent(context, id)
        val builder = notificationBuilder(context, CHANNEL_ALARM, android.app.Notification.PRIORITY_HIGH)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(reason)
            .setContentIntent(screen)
            .setCategory(android.app.Notification.CATEGORY_ALARM)
            .setVisibility(android.app.Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setDeleteIntent(actionIntent(context, "removed", id))
        if (fullScreenAllowed(context) && controlsAvailable(context)) builder.setFullScreenIntent(screen, true)
        builder.addAction(android.app.Notification.Action.Builder(null, "Snooze 10 min", actionIntent(context, "snooze", id)).build())
        builder.addAction(android.app.Notification.Action.Builder(null, "Dismiss", actionIntent(context, "dismiss", id)).build())
        if (Build.VERSION.SDK_INT < 26) {
            builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
            builder.setDefaults(android.app.Notification.DEFAULT_VIBRATE)
        }
        try {
            setFallbackAlarm(context, id, title, true)
            manager.notify(id.hashCode(), builder.build())
        } catch (_: SecurityException) {
            setFallbackAlarm(context, id, title, false)
        }
    }

    private fun deliverEventAdvance(context: Context, event: JSONObject) {
        ensureChannels(context)
        val id = "event:${event.optString("id")}".hashCode()
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.let { launch ->
            PendingIntent.getActivity(context, id, launch, PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        }
        val builder = notificationBuilder(context, CHANNEL_REMINDERS, android.app.Notification.PRIORITY_HIGH)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(event.optString("title", "Upcoming date"))
            .setContentText("Coming up soon")
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(android.app.Notification.CATEGORY_EVENT)
        if (Build.VERSION.SDK_INT < 26) {
            builder.setDefaults(android.app.Notification.DEFAULT_SOUND or android.app.Notification.DEFAULT_VIBRATE)
        }
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(id, builder.build())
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

    internal fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notificationAudio = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val alarmAudio = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val vibration = longArrayOf(0, 220, 120, 220)

        createMigratedChannel(
            manager, CHANNEL_REMINDERS, "Reminder alerts", "reminders",
            NotificationManager.IMPORTANCE_HIGH, NotificationManager.IMPORTANCE_DEFAULT,
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION), notificationAudio, true, vibration,
            "Heads-up alerts with sound for reminders.",
        )
        createMigratedChannel(
            manager, CHANNEL_ALARM, "Alarm alerts", "alarm_alerts",
            NotificationManager.IMPORTANCE_HIGH, NotificationManager.IMPORTANCE_HIGH,
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM), alarmAudio, true, vibration,
            "Audible alarm notice when continuous ringing cannot start.",
        )
        createMigratedChannel(
            manager, CHANNEL_ALARM_CONTROLS, "Ringing alarm controls", "alarm_controls",
            NotificationManager.IMPORTANCE_HIGH, NotificationManager.IMPORTANCE_LOW,
            null, alarmAudio, false, null,
            "Silent heads-up controls while alarm audio is ringing.",
        )
        if (manager.getNotificationChannel(CHANNEL_QUIET) == null) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL_QUIET, "Quiet alarms", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Silent alarm reminders during quiet mode"
                setSound(null, null)
                enableVibration(false)
            })
        }
        if (manager.getNotificationChannel(CHANNEL_FOREGROUND) == null) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL_FOREGROUND, "Active alarms", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Background playback status while alarms ring"
                setSound(null, null)
                enableVibration(false)
            })
        }
    }

    private fun createMigratedChannel(
        manager: NotificationManager,
        id: String,
        name: String,
        oldId: String,
        defaultImportance: Int,
        oldDefaultImportance: Int,
        defaultSound: Uri?,
        audioAttributes: AudioAttributes,
        vibrate: Boolean,
        vibrationPattern: LongArray?,
        description: String,
    ) {
        if (manager.getNotificationChannel(id) != null) return
        val old = manager.getNotificationChannel(oldId)
        val preserveImportance = old != null && (
            (Build.VERSION.SDK_INT >= 29 && old.hasUserSetImportance()) ||
                (Build.VERSION.SDK_INT < 29 && old.importance != oldDefaultImportance)
            )
        val migratedImportance = if (preserveImportance) old!!.importance else defaultImportance
        val channel = NotificationChannel(id, name, migratedImportance).apply {
            this.description = description
            setSound(defaultSound, if (defaultSound == null) null else audioAttributes)
            enableVibration(vibrate)
            vibrationPattern?.let { this.vibrationPattern = it }
            if (old != null) {
                val preserveSound = if (Build.VERSION.SDK_INT >= 30) {
                    old.hasUserSetSound() || old.sound == null
                } else {
                    old.sound == null || old.sound != defaultSound
                }
                if (preserveSound) setSound(old.sound, old.audioAttributes)
                if (old.shouldVibrate() && old.vibrationPattern != null) {
                    enableVibration(true)
                    this.vibrationPattern = old.vibrationPattern
                }
            }
        }
        manager.createNotificationChannel(channel)
    }

    private fun notificationBuilder(context: Context, channelId: String, legacyPriority: Int): android.app.Notification.Builder =
        if (Build.VERSION.SDK_INT >= 26) android.app.Notification.Builder(context, channelId)
        else android.app.Notification.Builder(context).setPriority(legacyPriority)

    private fun channelState(channel: NotificationChannel?, globallyEnabled: Boolean): Map<String, Any> {
        if (channel == null) return mapOf("enabled" to false, "headsUp" to false, "sound" to false, "vibration" to false, "importance" to 0)
        return mapOf(
            "enabled" to (globallyEnabled && channel.importance != NotificationManager.IMPORTANCE_NONE),
            "headsUp" to (channel.importance >= NotificationManager.IMPORTANCE_HIGH),
            "sound" to (channel.sound != null),
            "vibration" to channel.shouldVibrate(),
            "importance" to channel.importance,
        )
    }

    private fun legacyChannelState(globallyEnabled: Boolean): Map<String, Any> = mapOf(
        "enabled" to globallyEnabled,
        "headsUp" to globallyEnabled,
        "sound" to globallyEnabled,
        "vibration" to globallyEnabled,
        "importance" to NotificationManager.IMPORTANCE_HIGH,
    )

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
        preferences(context).edit().putString(FALLBACK, values.toString()).commit()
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

    private const val CHANNEL_REMINDERS = "reminders_v2"
    private const val CHANNEL_ALARM = "alarm_alerts_v2"
    private const val CHANNEL_ALARM_CONTROLS = "alarm_controls_v2"
    private const val CHANNEL_FOREGROUND = "active_alarms"
    private const val CHANNEL_QUIET = "quiet_alarms_v1"
    private const val TYPE_APPROXIMATE = "approximate"
    private const val TYPE_EXACT = "exact"
    private const val TYPE_ALARM_CLOCK = "alarm_clock"
}

private fun Context.startForegroundServiceCompat(intent: Intent) {
    if (Build.VERSION.SDK_INT >= 26) startForegroundService(intent) else startService(intent)
}

class ReminderReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val key = intent.getStringExtra("key") ?: ""
        val scheduledType = intent.getStringExtra("scheduled_type")
        Thread {
            try { ScheduleStore.handleDelivery(context, key, scheduledType) } finally { pending.finish() }
        }.start()
    }
}

class AlarmActionReceiver : android.content.BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        when (intent.getStringExtra("action")) {
            "snooze" -> ScheduleStore.action(context, id, true)
            "dismiss", "removed" -> ScheduleStore.action(context, id, false)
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
