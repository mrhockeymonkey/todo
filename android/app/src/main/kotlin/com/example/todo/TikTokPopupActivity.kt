package io.github.mrhockeymonkey.todo

import android.app.Activity
import android.content.Context
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.TextView
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The full screen popup opened in front of TikTok by [TikTokPopupService].
 *
 * A real activity rather than an overlay, so that Android pauses TikTok while
 * it is up. It runs in a task of its own (see the manifest), so closing it
 * goes back to TikTok and not to the rest of this app.
 */
class TikTokPopupActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.tiktok_popup)
        val minutes = resources.getInteger(R.integer.tiktok_popup_interval_minutes)
        findViewById<TextView>(R.id.message).text =
            resources.getQuantityString(R.plurals.tiktok_popup_message, minutes, minutes)
        findViewById<Button>(R.id.dismiss).setOnClickListener(View.OnClickListener { finish() })
    }

    override fun onStart() {
        super.onStart()
        isShowing = true
    }

    override fun onResume() {
        super.onResume()
        // Recorded here so a popup that Android failed to open is tried again.
        saveShownMark(this, intent.getLongExtra(EXTRA_MARK, 0))
    }

    override fun onStop() {
        super.onStop()
        isShowing = false
        // Swiping home or locking the phone closes it too.
        finish()
    }

    companion object {
        const val EXTRA_MARK = "mark"

        /** Whether the popup is on screen. The service runs in the same process. */
        var isShowing = false
            private set

        private fun prefs(context: Context) = context.getSharedPreferences("tiktok_popup", Context.MODE_PRIVATE)

        private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

        /** The last interval mark shown today, so each is shown only once. */
        fun lastShownMark(context: Context): Long =
            if (prefs(context).getString("date", null) == today()) prefs(context).getLong("mark", 0) else 0

        private fun saveShownMark(context: Context, mark: Long) {
            prefs(context).edit().putString("date", today()).putLong("mark", mark).apply()
        }
    }
}
