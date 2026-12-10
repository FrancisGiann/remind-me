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
                    "requestNotifications" -> requestNotifications(result)
                    "openExactAlarmSettings" -> openExactAlarmSettings(result)
                    "openNotificationSettings" -> openNotificationSettings(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun permissionState(): Map<String, Boolean> {
        val notificationAllowed = if (Build.VERSION.SDK_INT >= 33) {
            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
        } else true
        val exactAllowed = Build.VERSION.SDK_INT < 31 ||
            (getSystemService(Context.ALARM_SERVICE) as AlarmManager).canScheduleExactAlarms()
        return mapOf("notifications" to notificationAllowed, "exactAlarms" to exactAllowed)
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
            android.content.pm.PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("request_in_progress", "A permission request is already active", null)
            return
        }
        pendingPermissionResult = result
        requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 514)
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
        try {
            startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            })
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    @Deprecated("Deprecated in Android, retained for Flutter permission result")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 514) {
            pendingPermissionResult?.success(grantResults.firstOrNull() ==
                android.content.pm.PackageManager.PERMISSION_GRANTED)
            pendingPermissionResult = null
        }
    }
}
