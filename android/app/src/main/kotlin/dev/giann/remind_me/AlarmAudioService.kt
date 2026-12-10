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
            ACTION_STOP -> intent.getStringExtra("id")?.let(active::remove)
            ACTION_STOP_ALL -> active.clear()
        }
        persistActive()
        if (active.isEmpty()) {
            stopPlayer()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf(startId)
            return START_NOT_STICKY
        }

        ensureChannel()
        startForeground(SERVICE_NOTIFICATION, serviceNotification())
        startPlayerIfNeeded()
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        stopPlayer()
        super.onDestroy()
    }

    private fun startPlayerIfNeeded() {
        if (player?.isPlaying == true) return
        stopPlayer()
        try {
            val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                ?: return
            player = MediaPlayer.create(this, uri)?.apply {
                setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build())
                isLooping = true
                start()
            }
        } catch (_: Exception) {
            stopPlayer()
        }
    }

    private fun stopPlayer() {
        try { player?.stop() } catch (_: Exception) { }
        try { player?.release() } catch (_: Exception) { }
        player = null
    }

    private fun serviceNotification(): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, SERVICE_NOTIFICATION, it, PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        }
        val dismissAll = Intent(this, AlarmActionReceiver::class.java).apply {
            action = "dev.giann.remind_me.action.DISMISS_ALL"
            putExtra("action", "dismiss_all")
            data = android.net.Uri.parse("remindme://dismiss-all")
        }
        val actionIntent = PendingIntent.getBroadcast(this, SERVICE_NOTIFICATION, dismissAll,
            PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        val title = if (active.size == 1) active.values.first() else "${active.size} alarms are ringing"
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
            else Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        builder.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Alarm ringing")
            .setContentText(title)
            .setContentIntent(launch)
            .setCategory(Notification.CATEGORY_ALARM)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, "Dismiss all", actionIntent).build())
        return builder.build()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Active alarms", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Ongoing controls while an alarm rings"
                setSound(null, null)
            })
        }
    }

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
        getSharedPreferences(PREFS, MODE_PRIVATE).edit().putString(ACTIVE, json.toString()).apply()
    }
}
