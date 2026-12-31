package io.github.mrhockeymonkey.todo

import io.github.mrhockeymonkey.todo.UsageCalculator.ACTIVITY_PAUSED
import io.github.mrhockeymonkey.todo.UsageCalculator.ACTIVITY_RESUMED
import io.github.mrhockeymonkey.todo.UsageCalculator.ACTIVITY_STOPPED
import io.github.mrhockeymonkey.todo.UsageCalculator.DEVICE_STARTUP
import io.github.mrhockeymonkey.todo.UsageCalculator.SCREEN_NON_INTERACTIVE
import org.junit.Assert.assertEquals
import org.junit.Test

class UsageCalculatorTest {
    private val app = "app.one"
    private val other = "app.two"

    private fun event(type: Int, time: Long, pkg: String = app, name: String = "Main") =
        UsageEvent(pkg, name, type, time)

    private fun usage(vararg events: UsageEvent, dayStart: Long = 0, now: Long = 1000) =
        UsageCalculator.calculate(events.toList(), listOf(app, other), dayStart, now)

    @Test
    fun addsUpSeparateSessionsPerApp() {
        val result = usage(
            event(ACTIVITY_RESUMED, 100),
            event(ACTIVITY_PAUSED, 200),
            event(ACTIVITY_RESUMED, 200, other),
            event(ACTIVITY_PAUSED, 500, other),
            event(ACTIVITY_RESUMED, 600),
            event(ACTIVITY_PAUSED, 650),
        )
        assertEquals(AppUsage(150, false), result[app])
        assertEquals(AppUsage(300, false), result[other])
    }

    @Test
    fun countsAnOpenSessionUpToNow() {
        assertEquals(AppUsage(900, true), usage(event(ACTIVITY_RESUMED, 100))[app])
    }

    @Test
    fun movingBetweenActivitiesOfOneAppDoesNotEndTheSession() {
        val result = usage(
            event(ACTIVITY_RESUMED, 100, name = "A"),
            event(ACTIVITY_RESUMED, 200, name = "B"),
            event(ACTIVITY_PAUSED, 210, name = "A"),
            event(ACTIVITY_STOPPED, 220, name = "A"),
            event(ACTIVITY_PAUSED, 400, name = "B"),
        )
        assertEquals(AppUsage(300, false), result[app])
    }

    @Test
    fun lateStopOfAnEarlierInstanceIsIgnored() {
        val result = usage(
            event(ACTIVITY_RESUMED, 100),
            event(ACTIVITY_PAUSED, 200),
            event(ACTIVITY_RESUMED, 200),
            event(ACTIVITY_STOPPED, 210),
        )
        assertEquals(AppUsage(900, true), result[app])
    }

    @Test
    fun stopWithoutPauseEndsTheSession() {
        val result = usage(event(ACTIVITY_RESUMED, 100), event(ACTIVITY_STOPPED, 300))
        assertEquals(AppUsage(200, false), result[app])
    }

    @Test
    fun screenOffEndsTheSession() {
        val result = usage(event(ACTIVITY_RESUMED, 100), event(SCREEN_NON_INTERACTIVE, 300, "android"))
        assertEquals(AppUsage(200, false), result[app])
    }

    @Test
    fun sessionLostToACrashIsDropped() {
        val result = usage(event(ACTIVITY_RESUMED, 100), event(DEVICE_STARTUP, 500, "android"))
        assertEquals(AppUsage(0, false), result[app])
    }

    @Test
    fun onlyTimeAfterMidnightCounts() {
        val result = usage(
            event(ACTIVITY_RESUMED, 100),
            event(ACTIVITY_PAUSED, 200),
            event(ACTIVITY_RESUMED, 400),
            event(ACTIVITY_PAUSED, 700),
            dayStart = 500,
        )
        assertEquals(AppUsage(200, false), result[app])
    }
}
