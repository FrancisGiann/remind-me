package dev.giann.remind_me

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import org.json.JSONObject

class AlarmAudioService : Service() {
    companion object {
        const val ACTION_START = "dev.giann.remind_me.action.START_ALARM"
        const val ACTION_STOP = "dev.giann.remind_me.action.STOP_ALARM"
        const val ACTION_STOP_ALL = "dev.giann.remind_me.action.STOP_ALL_ALARMS"
        private const val PREFS = "remind_me_store"
        private const val ACTIVE = "active_alarms_json"
        private const val SERVICE_NOTIFICATION = 900001
        private const val CHANNEL = "active_alarms"
    }

    private var player: MediaPlayer? = null
    private var active = LinkedHashMap<String, String>()

    override fun onCreate() {
        super.onCreate()
        active = readActive()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) active = readActive()
        when (intent?.action) {
            ACTION_START -> {
                val id = intent.getStringExtra("id")
                if (!id.isNullOrBlank()) active[id] = intent.getStringExtra("title") ?: "Reminder"
            }
            ACTION_STOP -> intent.getStringExtra("id")?.let { id ->
                active.remove(id)
                notificationManager().cancel(id.hashCode())
            }
            ACTION_STOP_ALL -> {
                active.keys.forEach { notificationManager().cancel(it.hashCode()) }
                active.clear()
            }
        }
        persistActive()
        if (active.isEmpty()) {
            stopPlayer()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf(startId)
            return START_NOT_STICKY
        }

        ScheduleStore.ensureChannels(this)
        try {
            startForeground(SERVICE_NOTIFICATION, serviceNotification())
        } catch (_: Exception) {
            fallbackActive("Short alert · continuous ringing could not start on this device.")
            return START_NOT_STICKY
        }

        if (!startPlayerIfNeeded()) {
            fallbackActive("Short alert · alarm audio could not start on this device.")
            return START_NOT_STICKY
        }
        active.forEach { (id, title) -> ScheduleStore.postRingingControls(this, id, title) }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        stopPlayer()
        super.onDestroy()
    }

    private fun startPlayerIfNeeded(): Boolean {
        if (player?.isPlaying == true) return true
        stopPlayer()
        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: return false
        val candidate = MediaPlayer()
        return try {
            candidate.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            candidate.setDataSource(this, uri)
            candidate.isLooping = true
            candidate.prepare()
            candidate.start()
            if (!candidate.isPlaying) throw IllegalStateException("Alarm audio did not start")
            player = candidate
            true
        } catch (_: Exception) {
            try {
                candidate.release()
            } catch (_: Exception) {
                // The player can already be released after a failed prepare.
            }
            false
        }
    }

    private fun stopPlayer() {
        val current = player ?: return
        player = null
        try {
            if (current.isPlaying) current.stop()
        } catch (_: Exception) {
            // A failed player can already be in the stopped state.
        } finally {
            try {
                current.release()
            } catch (_: Exception) {
                // Release is best-effort after decoder or audio service failures.
            }
        }
    }

    private fun fallbackActive(reason: String) {
        val failed = active.toMap()
        active.clear()
        persistActive()
        stopPlayer()
        failed.forEach { (id, title) -> ScheduleStore.postFallbackAlarm(this, id, title, reason) }
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun serviceNotification(): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(
                this,
                SERVICE_NOTIFICATION,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0,
            )
        }
        val title = if (active.size == 1) active.values.first() else "${active.size} alarms are ringing"
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
        else Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        return builder
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Alarm audio is active")
            .setContentText(title)
            .setContentIntent(launch)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }

    private fun notificationManager() = getSystemService(NOTIFICATION_SERVICE) as NotificationManager

    private fun readActive(): LinkedHashMap<String, String> {
        val raw = getSharedPreferences(PREFS, MODE_PRIVATE).getString(ACTIVE, "{}")
        val json = try { JSONObject(raw ?: "{}") } catch (_: Exception) { JSONObject() }
        val result = LinkedHashMap<String, String>()
        val keys = json.keys()
        while (keys.hasNext()) {
            val key = keys.next()
            result[key] = json.optString(key, "Reminder")
        }
        return result
    }

    private fun persistActive() {
        val json = JSONObject()
        active.forEach { (id, title) -> json.put(id, title) }
        getSharedPreferences(PREFS, MODE_PRIVATE).edit().putString(ACTIVE, json.toString()).commit()
    }
}
