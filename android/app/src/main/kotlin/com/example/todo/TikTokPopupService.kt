package io.github.mrhockeymonkey.todo

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.PixelFormat
import android.media.AudioManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.KeyEvent
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import android.window.OnBackInvokedDispatcher
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Covers TikTok with a popup at every 15 minutes of TikTok time used today.
 *
 * The accessibility events (limited to TikTok, see tiktok_popup_service.xml)
 * only tell us TikTok is being used; the time itself comes from [UsageReader].
 * Nothing polls: a single timer is set for the next 15-minute mark.
 */
class TikTokPopupService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private val checkUsage = Runnable { check() }
    private var checkPending = false
    private var popup: LinearLayout? = null

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> {
                    cancelCheck()
                    hidePopup()
                }
                // TikTok may already be in front, without sending a new event.
                Intent.ACTION_USER_PRESENT -> scheduleCheck(SETTLE_MS)
            }
        }
    }

    override fun onServiceConnected() {
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        // Both are protected system broadcasts, so no export flag is needed.
        registerReceiver(screenReceiver, filter)
        scheduleCheck(SETTLE_MS)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        // Wait a moment so the usage log includes TikTok coming to the front.
        if (!checkPending && popup == null) scheduleCheck(SETTLE_MS)
    }

    override fun onInterrupt() = Unit

    override fun onUnbind(intent: Intent?): Boolean {
        cancelCheck()
        hidePopup()
        runCatching { unregisterReceiver(screenReceiver) }
        return super.onUnbind(intent)
    }

    private fun scheduleCheck(delayMs: Long) {
        cancelCheck()
        checkPending = true
        handler.postDelayed(checkUsage, delayMs)
    }

    private fun cancelCheck() {
        handler.removeCallbacks(checkUsage)
        checkPending = false
    }

    private fun check() {
        checkPending = false
        if (popup != null) return

        val usage = UsageReader.today(this, TIKTOK_PACKAGES).values
        // Not in front: the next TikTok event starts the timer again.
        if (usage.none { it.inForeground }) return

        val totalMs = usage.sumOf { it.durationMs }
        val reachedMark = totalMs / INTERVAL_MS
        if (reachedMark > lastShownMark()) {
            showPopup()
            saveShownMark(reachedMark)
        } else {
            scheduleCheck((reachedMark + 1) * INTERVAL_MS - totalMs)
        }
    }

    private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun prefs() = getSharedPreferences("tiktok_popup", Context.MODE_PRIVATE)

    /** The last 15-minute mark shown today, so each is shown only once. */
    private fun lastShownMark(): Long =
        if (prefs().getString("date", null) == today()) prefs().getLong("mark", 0) else 0

    private fun saveShownMark(mark: Long) {
        prefs().edit().putString("date", today()).putLong("mark", mark).apply()
    }

    private fun showPopup() {
        val view = object : LinearLayout(this) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode != KeyEvent.KEYCODE_BACK) return super.dispatchKeyEvent(event)
                if (event.action == KeyEvent.ACTION_UP) dismiss()
                return true
            }

            override fun onAttachedToWindow() {
                super.onAttachedToWindow()
                // Newer Android reports "back" here rather than as a key press.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    findOnBackInvokedDispatcher()?.registerOnBackInvokedCallback(
                        OnBackInvokedDispatcher.PRIORITY_DEFAULT,
                    ) { dismiss() }
                }
            }
        }.apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.rgb(0x07, 0x61, 0x8e))
        }

        view.addView(TextView(this).apply {
            text = getString(R.string.tiktok_popup_message)
            setTextColor(Color.WHITE)
            textSize = 28f
            gravity = Gravity.CENTER
            setPadding(64, 64, 64, 64)
        })
        view.addView(
            Button(this).apply {
                text = getString(R.string.tiktok_popup_dismiss)
                setOnClickListener { dismiss() }
            },
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.OPAQUE,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            params.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) params.fitInsetsTypes = 0

        windowManager().addView(view, params)
        popup = view

        // Asks TikTok to pause its video while the popup is up.
        @Suppress("DEPRECATION")
        audioManager().requestAudioFocus(
            null,
            AudioManager.STREAM_MUSIC,
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
        )
    }

    private fun dismiss() {
        hidePopup()
        scheduleCheck(SETTLE_MS)
    }

    private fun hidePopup() {
        val view = popup ?: return
        popup = null
        windowManager().removeView(view)
        @Suppress("DEPRECATION")
        audioManager().abandonAudioFocus(null)
    }

    private fun windowManager() = getSystemService(Context.WINDOW_SERVICE) as WindowManager

    private fun audioManager() = getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private companion object {
        /** Keep in step with android:packageNames in tiktok_popup_service.xml. */
        val TIKTOK_PACKAGES = listOf("com.zhiliaoapp.musically", "com.ss.android.ugc.trill")
        const val INTERVAL_MS = 15 * 60 * 1000L
        const val SETTLE_MS = 1000L
    }
}
