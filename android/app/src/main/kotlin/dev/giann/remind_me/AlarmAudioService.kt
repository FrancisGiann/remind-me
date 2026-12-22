package dev.giann.remind_me

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock

/** One bounded player for all alarms. Playback requires a posted, actionable notification. */
class AlarmAudioService : Service() {
    companion object {
        const val ACTION_START = "dev.giann.remind_me.action.START_ALARM"
        private const val SERVICE_NOTIFICATION = 900001
        private const val CHANNEL = "active_alarms"
        private const val POST_GRACE_MS = 4_000L
        private const val MAX_RING_MS = 120_000L
        @Volatile private var instance: AlarmAudioService? = null

        fun isRunning() = instance != null

        fun refresh() {
            val service = instance ?: return
            service.handler.post { if (instance === service) service.checkAlarms() }
        }
    }

    private data class Session(val started: Long, var confirmed: Boolean = false)
    private val sessions = mutableMapOf<String, Session>()
    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var foreground = false
    private val watchdog = Runnable { checkAlarms() }

    override fun onCreate() {
        super.onCreate()
        ScheduleStore.clearRinging(this)
        instance = this
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action != ACTION_START) {
            finishService()
            return START_NOT_STICKY
        }
        val id = intent.getStringExtra("id")
        val title = intent.getStringExtra("title") ?: "Reminder"
        try {
            ScheduleStore.ensureChannels(this)
            if (!foreground) {
                startForeground(SERVICE_NOTIFICATION, serviceNotification())
                foreground = true
            }
        } catch (_: Exception) {
            if (id != null) ScheduleStore.postFallbackAlarm(this, id, title, "Alarm audio could not start.")
            finishService()
            return START_NOT_STICKY
        }
        if (id.isNullOrBlank() || sessions.containsKey(id)) {
            checkAlarms()
            return START_NOT_STICKY
        }
        if (QuietMode.isQuiet(this)) {
            ScheduleStore.postQuietAlarm(this, id, title)
        } else if (!audioAllowed() || !ScheduleStore.controlsAvailable(this)) {
            ScheduleStore.postFallbackAlarm(this, id, title, "Continuous ringing is unavailable. Check notification and Do Not Disturb settings.")
        } else if (ScheduleStore.addRinging(this, id, title)) {
            sessions[id] = Session(SystemClock.elapsedRealtime())
            if (!ScheduleStore.postRingingControls(this, id, title)) {
                endSession(id, "Alarm controls could not be displayed.")
            }
        }
        checkAlarms()
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun audioAllowed(): Boolean {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        // Be conservative when Android reports an unknown or restricted interruption filter.
        return manager.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL
    }

    private fun checkAlarms() {
        handler.removeCallbacks(watchdog)
        val live = ScheduleStore.ringing(this)
        val now = SystemClock.elapsedRealtime()
        for ((id, session) in sessions.toMap()) {
            when {
                id !in live -> endSession(id)
                !audioAllowed() || !ScheduleStore.controlsAvailable(this) ->
                    endSession(id, "Alarm audio stopped because alerts are unavailable.")
                now - session.started >= MAX_RING_MS -> endSession(id)
                ScheduleStore.controlPosted(this, id) -> session.confirmed = true
                session.confirmed -> endSession(id)
                now - session.started >= POST_GRACE_MS -> endSession(id, "Alarm controls could not be displayed.")
            }
        }
        if (sessions.isEmpty()) {
            finishService()
            return
        }
        if (sessions.values.any { it.confirmed }) {
            if (!startPlayerIfNeeded()) {
                sessions.keys.toList().forEach { endSession(it, "Alarm audio could not start.") }
                finishService()
                return
            }
        } else {
            stopPlayer()
        }
        handler.postDelayed(watchdog, 500)
    }

    private fun endSession(id: String, fallback: String? = null) {
        sessions.remove(id) ?: return
        val title = ScheduleStore.ringing(this)[id]
        ScheduleStore.endRinging(this, id)
        if (fallback != null && title != null) ScheduleStore.postFallbackAlarm(this, id, title, fallback)
    }

    private fun finishService() {
        handler.removeCallbacks(watchdog)
        stopPlayer()
        sessions.keys.toList().forEach { ScheduleStore.endRinging(this, it) }
        sessions.clear()
        if (foreground) stopForeground(STOP_FOREGROUND_REMOVE)
        foreground = false
        stopSelf()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        stopPlayer()
        ScheduleStore.clearRinging(this)
        sessions.clear()
        if (instance === this) instance = null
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
            candidate.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
            candidate.isLooping = true
            candidate.setOnErrorListener { _, _, _ ->
                handler.post {
                    sessions.keys.toList().forEach { endSession(it, "Alarm audio stopped.") }
                    finishService()
                }
                true
            }
            candidate.prepare()
            candidate.start()
            if (!candidate.isPlaying) throw IllegalStateException("Alarm audio did not start")
            player = candidate
            true
        } catch (_: Exception) {
            try { candidate.release() } catch (_: Exception) { }
            false
        }
    }

    private fun stopPlayer() {
        val current = player ?: return
        player = null
        try {
            if (current.isPlaying) current.stop()
        } catch (_: Exception) {
        } finally {
            try { current.release() } catch (_: Exception) { }
        }
    }

    private fun serviceNotification(): Notification {
        val launch = packageManager.getLaunchIntentForPackage(packageName)?.let {
            PendingIntent.getActivity(this, SERVICE_NOTIFICATION, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL)
        else Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        return builder.setSmallIcon(R.drawable.ic_notification)
            .setContentTitle("Alarm service")
            .setContentIntent(launch)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .build()
    }
}
