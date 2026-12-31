package io.github.mrhockeymonkey.todo

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent

/**
 * Opens [TikTokPopupActivity] in front of TikTok at regular intervals of TikTok time used today.
 * The interval is tiktok_popup_interval_minutes, which differs per flavor.
 *
 * The accessibility events (limited to TikTok, see tiktok_popup_service.xml)
 * only tell us TikTok is being used; the time itself comes from [UsageReader].
 * Nothing polls: a single timer is set for the next mark.
 */
class TikTokPopupService : AccessibilityService() {
    private val handler = Handler(Looper.getMainLooper())
    private val checkUsage = Runnable { check() }
    private var checkPending = false

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                Intent.ACTION_SCREEN_OFF -> cancelCheck()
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
        if (!checkPending) scheduleCheck(SETTLE_MS)
    }

    override fun onInterrupt() = Unit

    override fun onUnbind(intent: Intent?): Boolean {
        cancelCheck()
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

        val usage = UsageReader.today(this, TIKTOK_PACKAGES).values
        if (usage.none { it.inForeground }) {
            // Behind our popup: look again, in case returning to TikTok sends no event.
            // Otherwise it has been left, and the next TikTok event starts the timer again.
            if (TikTokPopupActivity.isShowing) scheduleCheck(POPUP_RECHECK_MS)
            return
        }

        val intervalMs = resources.getInteger(R.integer.tiktok_popup_interval_minutes) * 60_000L
        val totalMs = usage.sumOf { it.durationMs }
        val reachedMark = totalMs / intervalMs
        if (reachedMark > TikTokPopupActivity.lastShownMark(this)) showPopup(reachedMark)
        // If TikTok has been left by then, the check just stops.
        scheduleCheck((reachedMark + 1) * intervalMs - totalMs)
    }

    private fun showPopup(mark: Long) {
        // Android lets an enabled accessibility service open a screen from the background.
        startActivity(
            Intent(this, TikTokPopupActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                .putExtra(TikTokPopupActivity.EXTRA_MARK, mark),
        )
    }

    private companion object {
        /** Keep in step with android:packageNames in tiktok_popup_service.xml. */
        val TIKTOK_PACKAGES = listOf("com.zhiliaoapp.musically", "com.ss.android.ugc.trill")
        const val SETTLE_MS = 1000L
        const val POPUP_RECHECK_MS = 5000L
    }
}
