package dev.giann.remind_me

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/** Opened only by the alarm notification's full-screen or content intent. */
class RingingAlarmActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private var selected: String? = null
    private var rendered: List<Pair<String, String>>? = null
    private val poll = object : Runnable {
        override fun run() {
            updateScreen()
            if (!isFinishing) handler.postDelayed(this, 500)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON)
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        selected = savedInstanceState?.getString("selected") ?: intent.getStringExtra("id")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        selected = intent.getStringExtra("id")
        rendered = null
        updateScreen()
    }

    override fun onResume() {
        super.onResume()
        handler.post(poll)
    }

    override fun onPause() {
        handler.removeCallbacks(poll)
        super.onPause()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("selected", selected)
        super.onSaveInstanceState(outState)
    }

    @Suppress("DEPRECATION")
    private fun updateScreen() {
        val alarms = ScheduleStore.activeAlarms(this).map { it.getValue("id") to it.getValue("title") }
        if (alarms.isEmpty()) {
            finish()
            return
        }
        if (selected !in alarms.map { it.first }) selected = alarms.first().first
        if (alarms == rendered) return
        rendered = alarms
        val id = selected ?: return
        val title = alarms.first { it.first == id }.second
        val body = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(24), dp(32), dp(24), dp(32))
            setBackgroundColor(AlarmUi.PAPER)
            isFocusableInTouchMode = true
        }
        body.addView(AlarmUi.label(this, "REMIND ME  ·  ALARM", 13, AlarmUi.GREEN, bold = true))
        body.addView(AlarmUi.label(this, title, 32, AlarmUi.INK, bold = true).apply {
            setPadding(0, dp(24), 0, dp(12))
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
        })
        body.addView(AlarmUi.label(this, "Snooze for 10 minutes or dismiss this alarm.", 16, AlarmUi.MUTED))
        body.addView(AlarmUi.button(this, "Snooze 10 min", true) {
            ScheduleStore.action(this, id, true)
            rendered = null
            updateScreen()
        }, AlarmUi.rowParams(this))
        body.addView(AlarmUi.button(this, "Dismiss", false) {
            ScheduleStore.action(this, id, false)
            rendered = null
            updateScreen()
        }, AlarmUi.rowParams(this))
        if (alarms.size > 1) {
            body.addView(AlarmUi.label(this, "Other active alarms", 14, AlarmUi.MUTED, bold = true).apply {
                setPadding(0, dp(20), 0, 0)
            })
            alarms.filter { it.first != id }.forEach { (otherId, otherTitle) ->
                body.addView(AlarmUi.button(this, otherTitle, false) {
                    selected = otherId
                    rendered = null
                    updateScreen()
                }, AlarmUi.rowParams(this))
            }
        }
        setContentView(ScrollView(this).apply {
            isFillViewport = true
            setBackgroundColor(AlarmUi.PAPER)
            addView(body)
        })
    }

    private fun dp(value: Int) = AlarmUi.dp(this, value)
}

internal object AlarmUi {
    val PAPER = Color.rgb(244, 243, 238)
    val INK = Color.rgb(23, 35, 30)
    val MUTED = Color.rgb(104, 115, 106)
    val GREEN = Color.rgb(70, 96, 45)

    fun dp(activity: Activity, value: Int) = (value * activity.resources.displayMetrics.density + 0.5f).toInt()

    fun label(activity: Activity, value: String, size: Int, color: Int, bold: Boolean = false) =
        TextView(activity).apply {
            text = value
            textSize = size.toFloat()
            setTextColor(color)
            gravity = Gravity.CENTER
            if (bold) typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        }

    fun button(activity: Activity, value: String, primary: Boolean, action: () -> Unit): Button =
        Button(activity).apply {
            text = value
            isAllCaps = false
            textSize = 16f
            setTextColor(if (primary) INK else GREEN)
            background = GradientDrawable().apply {
                cornerRadius = dp(activity, 24).toFloat()
                setColor(if (primary) Color.rgb(216, 245, 108) else Color.rgb(233, 235, 228))
            }
            setOnClickListener { action() }
        }

    fun rowParams(activity: Activity) = LinearLayout.LayoutParams(
        LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT,
    ).apply { topMargin = dp(activity, 12) }
}
