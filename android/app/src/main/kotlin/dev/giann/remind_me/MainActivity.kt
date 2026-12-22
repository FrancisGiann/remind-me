package dev.giann.remind_me

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "dev.giann.remind_me/native"
    private var pendingPermissionResult: MethodChannel.Result? = null

    private companion object {
        const val PREFS = "remind_me_store"
        const val SETUP_COMPLETE = "setup_complete"
        const val NOTIFICATION_PROMPTED = "notifications_prompted"
        const val NOTIFICATION_REQUEST_CODE = 514
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "loadSchedule" -> result.success(ScheduleStore.load(this))
                    "saveSchedule" -> {
                        val json = call.argument<String>("json")
                        if (json == null) result.error("bad_data", "Missing schedule", null)
                        else result.success(ScheduleStore.save(this, json))
                    }
                    "permissions" -> {
                        ScheduleStore.sync(this)
                        result.success(permissionState())
                    }
                    "setupComplete" -> result.success(
                        getSharedPreferences(PREFS, MODE_PRIVATE).getBoolean(SETUP_COMPLETE, false)
                    )
                    "completeSetup" -> {
                        val saved = getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                            .putBoolean(SETUP_COMPLETE, true)
                            .commit()
                        result.success(saved)
                    }
                    "activeAlarms" -> result.success(ScheduleStore.activeAlarms(this))
                    "stopAlarm" -> {
                        val id = call.argument<String>("id")
                        if (id == null) result.error("bad_data", "Missing alarm ID", null)
                        else result.success(ScheduleStore.action(this, id, false))
                    }
                    "snoozeAlarm" -> {
                        val id = call.argument<String>("id")
                        if (id == null) result.error("bad_data", "Missing alarm ID", null)
                        else result.success(ScheduleStore.action(this, id, true))
                    }
                    "openAlarmSettings" -> {
                        try {
                            startActivity(Intent(this, AlarmSettingsActivity::class.java))
                            result.success(true)
                        } catch (_: Exception) { result.success(false) }
                    }
                    "requestNotifications" -> requestNotifications(result)
                    "openExactAlarmSettings" -> openExactAlarmSettings(result)
                    "openNotificationSettings" -> openNotificationSettings(result)
                    "openNotificationChannelSettings" -> {
                        val channel = call.argument<String>("channel")
                        result.success(if (channel == null) false else openNotificationChannelSettings(channel))
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun permissionState(): Map<String, Any> {
        val runtimeGranted = if (Build.VERSION.SDK_INT >= 33) {
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
        } else true
        val notificationsEnabled = runtimeGranted &&
            (getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager)
                .areNotificationsEnabled()
        val prompted = getSharedPreferences(PREFS, MODE_PRIVATE)
            .getBoolean(NOTIFICATION_PROMPTED, false)
        val canAskAgain = Build.VERSION.SDK_INT >= 33 && !runtimeGranted &&
            (!prompted || shouldShowRequestPermissionRationale(android.Manifest.permission.POST_NOTIFICATIONS))
        val exactAllowed = Build.VERSION.SDK_INT < 31 ||
            (getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        return mapOf(
            "notifications" to notificationsEnabled,
            "runtimeNotifications" to runtimeGranted,
            "notificationsPrompted" to prompted,
            "notificationsCanAskAgain" to canAskAgain,
            "notificationsNeedSettings" to (!notificationsEnabled && !canAskAgain),
            "exactAlarms" to exactAllowed,
            "notificationChannels" to ScheduleStore.notificationChannelState(this),
        )
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        val state = permissionState()
        if (state["notifications"] == true) {
            result.success(state)
            return
        }
        if (state["notificationsCanAskAgain"] != true) {
            val opened = launchNotificationSettings()
            result.success(permissionState() + ("settingsOpened" to opened))
            return
        }
        if (pendingPermissionResult != null) {
            result.error("request_in_progress", "A permission request is already active", null)
            return
        }
        pendingPermissionResult = result
        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), NOTIFICATION_REQUEST_CODE)
    }

    private fun openExactAlarmSettings(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 31) {
            result.success(true)
            return
        }
        try {
            startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                data = Uri.parse("package:$packageName")
            })
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun openNotificationSettings(result: MethodChannel.Result) {
        result.success(launchNotificationSettings())
    }

    private fun openNotificationChannelSettings(channel: String): Boolean {
        if (Build.VERSION.SDK_INT < 26) return launchNotificationSettings()
        val channelId = when (channel) {
            "reminders" -> "reminders_v2"
            "alarmAlerts" -> "alarm_alerts_v2"
            "alarmControls" -> "alarm_controls_v2"
            else -> return false
        }
        return try {
            startActivity(Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
            })
            true
        } catch (_: Exception) {
            launchNotificationSettings()
        }
    }

    private fun launchNotificationSettings(): Boolean {
        try {
            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            })
            return true
        } catch (_: Exception) {
            return try {
                startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                })
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    @Deprecated("Deprecated in Android, retained for Flutter permission result")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATION_REQUEST_CODE) {
            if (grantResults.isNotEmpty()) {
                getSharedPreferences(PREFS, MODE_PRIVATE).edit()
                    .putBoolean(NOTIFICATION_PROMPTED, true)
                    .apply()
            }
            pendingPermissionResult?.success(permissionState())
            pendingPermissionResult = null
        }
    }
}
