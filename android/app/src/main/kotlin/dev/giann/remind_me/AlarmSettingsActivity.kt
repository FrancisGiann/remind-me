package dev.giann.remind_me

import android.app.Activity
import android.app.AlertDialog
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.Gravity
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.Switch

/** Explicit opt-in settings for quiet delivery and Android's full-screen alarm access. */
class AlarmSettingsActivity : Activity() {
    private lateinit var body: LinearLayout
    private val prefs get() = QuietMode.preferences(this)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(24), dp(32), dp(24), dp(32))
            setBackgroundColor(AlarmUi.PAPER)
        }
        setContentView(ScrollView(this).apply { addView(body) })
    }

    override fun onResume() {
        super.onResume()
        render()
    }

    private fun render() {
        body.removeAllViews()
        label("Alarm settings", 28, AlarmUi.INK, true)
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val fullScreen = Build.VERSION.SDK_INT < 34 || manager.canUseFullScreenIntent()
        label(if (fullScreen) "Full-screen alarm access is allowed." else "Full-screen alarm access is off.", 16, AlarmUi.MUTED)
        if (Build.VERSION.SDK_INT >= 34) {
            button("Open full-screen alarm settings") {
                open(Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:$packageName")))
            }
        }
        label("Android may show an expanded notification while the phone is unlocked.", 14, AlarmUi.MUTED)
        label("Quiet delivery", 22, AlarmUi.INK, true)
        switch("Manual quiet mode", prefs.getBoolean(QuietMode.MANUAL, false)) {
            prefs.edit().putBoolean(QuietMode.MANUAL, it).apply()
        }
        label("Keep alarms silent until you turn this off.", 14, AlarmUi.MUTED)
        val access = QuietMode.hasUsageAccess(this)
        switch("Quiet during games", prefs.getBoolean(QuietMode.GAMES, false)) {
            prefs.edit().putBoolean(QuietMode.GAMES, it).apply()
        }
        label(if (access) "Usage access is allowed." else "Usage access is off. Grant it to detect foreground games.", 14, AlarmUi.MUTED)
        button("Open usage access settings") { open(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)) }
        button("Choose additional games or apps") { chooseApps() }
        label("Detection uses recent foreground app events when an alarm is due. Some games are not labeled as games. Choose them here or use manual quiet mode. Split screen and unavailable usage events can limit detection.", 14, AlarmUi.MUTED)
        button("Done") { finish() }
    }

    private fun chooseApps() {
        val apps = QuietMode.launcherApps(this)
        if (apps.isEmpty()) {
            AlertDialog.Builder(this).setMessage("No launchable apps were found.").setPositiveButton("OK", null).show()
            return
        }
        val selected = prefs.getStringSet(QuietMode.PACKAGES, emptySet()).orEmpty().toMutableSet()
        AlertDialog.Builder(this)
            .setTitle("Quiet for selected apps")
            .setMultiChoiceItems(apps.map { it.second }.toTypedArray(),
                apps.map { it.first in selected }.toBooleanArray()) { _, index, checked ->
                if (checked) selected.add(apps[index].first) else selected.remove(apps[index].first)
            }
            .setPositiveButton("Save") { _, _ -> prefs.edit().putStringSet(QuietMode.PACKAGES, selected).apply() }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private fun label(text: String, size: Int, color: Int, bold: Boolean = false) {
        body.addView(AlarmUi.label(this, text, size, color, bold).apply {
            setPadding(0, dp(12), 0, dp(6))
        })
    }

    private fun button(text: String, action: () -> Unit) {
        body.addView(AlarmUi.button(this, text, false, action), AlarmUi.rowParams(this))
    }

    private fun switch(text: String, checked: Boolean, action: (Boolean) -> Unit) {
        body.addView(Switch(this).apply {
            this.text = text
            isChecked = checked
            setTextColor(AlarmUi.INK)
            setOnCheckedChangeListener { _, value -> action(value) }
        }, AlarmUi.rowParams(this))
    }

    private fun open(intent: Intent) {
        try { startActivity(intent) } catch (_: Exception) {
            AlertDialog.Builder(this).setMessage("This settings page is unavailable on this device.")
                .setPositiveButton("OK", null).show()
        }
    }

    private fun dp(value: Int) = AlarmUi.dp(this, value)
}
