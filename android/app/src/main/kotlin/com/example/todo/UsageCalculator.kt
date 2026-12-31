package io.github.mrhockeymonkey.todo

/** One entry from the system's usage event log, free of Android types so it can be unit tested. */
data class UsageEvent(
    val packageName: String,
    val className: String?,
    val type: Int,
    val timeMs: Long,
)

data class AppUsage(val durationMs: Long, val inForeground: Boolean)

object UsageCalculator {
    // Values of the android.app.usage.UsageEvents.Event constants.
    const val ACTIVITY_RESUMED = 1
    const val ACTIVITY_PAUSED = 2
    const val SCREEN_NON_INTERACTIVE = 16
    const val ACTIVITY_STOPPED = 23
    const val DEVICE_SHUTDOWN = 26
    const val DEVICE_STARTUP = 27

    private class PackageState {
        val resumed = mutableSetOf<String?>()

        /** Pauses per activity class that are still waiting for their "stopped" event. */
        val awaitingStop = mutableMapOf<String?, Int>()
        var since = 0L
        var totalMs = 0L
    }

    /**
     * Foreground time of each of [packages] between [dayStartMs] and [nowMs].
     * [events] must be in time order and should start before [dayStartMs], so
     * that a session running over midnight is picked up and cut there.
     */
    fun calculate(
        events: Iterable<UsageEvent>,
        packages: Collection<String>,
        dayStartMs: Long,
        nowMs: Long,
    ): Map<String, AppUsage> {
        val states = packages.associateWith { PackageState() }

        fun PackageState.close(endMs: Long) {
            totalMs += maxOf(0L, endMs - maxOf(since, dayStartMs))
            resumed.clear()
        }

        for (event in events) {
            when (event.type) {
                SCREEN_NON_INTERACTIVE, DEVICE_SHUTDOWN ->
                    states.values.filter { it.resumed.isNotEmpty() }.forEach { it.close(event.timeMs) }

                // The device went down without logging a shutdown, so we don't
                // know when the session ended. Drop it rather than guess.
                DEVICE_STARTUP -> states.values.forEach {
                    it.resumed.clear()
                    it.awaitingStop.clear()
                }

                else -> {
                    val state = states[event.packageName] ?: continue
                    val name = event.className
                    when (event.type) {
                        ACTIVITY_RESUMED -> {
                            if (state.resumed.isEmpty()) state.since = event.timeMs
                            state.resumed.add(name)
                        }

                        ACTIVITY_PAUSED -> {
                            state.awaitingStop.merge(name, 1, Int::plus)
                            if (state.resumed.remove(name) && state.resumed.isEmpty()) {
                                state.close(event.timeMs)
                            }
                        }

                        ACTIVITY_STOPPED -> {
                            // A "stopped" that follows a pause tells us nothing new, and may
                            // arrive after another instance of the same class has resumed.
                            val pending = state.awaitingStop[name] ?: 0
                            if (pending > 0) {
                                state.awaitingStop[name] = pending - 1
                            } else if (state.resumed.remove(name) && state.resumed.isEmpty()) {
                                state.close(event.timeMs)
                            }
                        }
                    }
                }
            }
        }

        return states.mapValues { (_, state) ->
            val open = state.resumed.isNotEmpty()
            if (open) state.close(nowMs)
            AppUsage(state.totalMs, open)
        }
    }
}
