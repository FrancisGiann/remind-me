package dev.giann.remind_me

import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager

/** Optional, local-only quiet mode. Usage events are read only when an alarm is due. */
internal object QuietMode {
    const val PREFS = "remind_me_quiet"
    const val MANUAL = "manual_quiet"
    const val GAMES = "quiet_games"
    const val PACKAGES = "quiet_packages"

    fun preferences(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun hasUsageAccess(context: Context): Boolean = try {
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= 29) {
            ops.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, android.os.Process.myUid(), context.packageName)
        }
        mode == AppOpsManager.MODE_ALLOWED
    } catch (_: Exception) { false }

    fun isQuiet(context: Context): Boolean {
        val prefs = preferences(context)
        if (prefs.getBoolean(MANUAL, false)) return true
        if (!prefs.getBoolean(GAMES, false) || !hasUsageAccess(context)) return false
        val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val keyguard = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!power.isInteractive || keyguard.isKeyguardLocked) return false
        val foreground = foregroundPackage(context) ?: return false
        if (foreground == context.packageName) return false
        if (foreground in prefs.getStringSet(PACKAGES, emptySet()).orEmpty()) return true
        if (Build.VERSION.SDK_INT < 26) return false
        return try {
            context.packageManager.getApplicationInfo(foreground, 0).category == ApplicationInfo.CATEGORY_GAME
        } catch (_: Exception) { false }
    }

    @Suppress("DEPRECATION")
    private fun foregroundPackage(context: Context): String? = try {
        val now = System.currentTimeMillis()
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = manager.queryEvents(now - 12 * 60 * 60_000L, now)
        val event = UsageEvents.Event()
        var foreground: String? = null
        while (events != null && events.hasNextEvent()) {
            events.getNextEvent(event)
            when (event.eventType) {
                UsageEvents.Event.MOVE_TO_FOREGROUND -> foreground = event.packageName
                UsageEvents.Event.MOVE_TO_BACKGROUND -> if (foreground == event.packageName) foreground = null
                UsageEvents.Event.SCREEN_NON_INTERACTIVE, UsageEvents.Event.KEYGUARD_SHOWN -> foreground = null
            }
        }
        foreground
    } catch (_: Exception) { null }

    fun launcherApps(context: Context): List<Pair<String, String>> {
        val manager = context.packageManager
        val query = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return try {
            manager.queryIntentActivities(query, 0)
                .mapNotNull { info ->
                    val pkg = info.activityInfo?.packageName ?: return@mapNotNull null
                    if (pkg == context.packageName) null else pkg to info.loadLabel(manager).toString()
                }.distinctBy { it.first }.sortedBy { it.second.lowercase() }
        } catch (_: Exception) { emptyList() }
    }
}
