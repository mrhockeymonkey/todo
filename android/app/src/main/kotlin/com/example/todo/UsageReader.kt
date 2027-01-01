package io.github.mrhockeymonkey.todo

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import java.util.Calendar

/** Reads today's app usage from the system. Needs the "Usage access" permission. */
object UsageReader {
    /** How far before midnight to read, to catch a session that was already running. */
    private const val LOOKBACK_MS = 6 * 60 * 60 * 1000L

    fun hasAccess(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        }
        if (mode == AppOpsManager.MODE_DEFAULT) {
            return context.checkSelfPermission(android.Manifest.permission.PACKAGE_USAGE_STATS) ==
                PackageManager.PERMISSION_GRANTED
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** Usage of [packages] since local midnight. */
    fun today(context: Context, packages: Collection<String>): Map<String, AppUsage> {
        val now = System.currentTimeMillis()
        val dayStart = startOfDay(now)
        val manager = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager

        val events = mutableListOf<UsageEvent>()
        // Null while the device is still locked after a reboot.
        val log: UsageEvents? = manager.queryEvents(dayStart - LOOKBACK_MS, now)
        val event = UsageEvents.Event()
        while (log != null && log.getNextEvent(event)) {
            events.add(UsageEvent(event.packageName, event.className, event.eventType, event.timeStamp))
        }

        return UsageCalculator.calculate(events, packages, dayStart, now)
    }

    private fun startOfDay(timeMs: Long): Long = Calendar.getInstance().apply {
        timeInMillis = timeMs
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }.timeInMillis
}
