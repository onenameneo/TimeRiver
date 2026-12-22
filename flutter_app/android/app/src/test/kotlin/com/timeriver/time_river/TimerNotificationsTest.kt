package com.timeriver.time_river

import android.os.Build
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TimerNotificationsTest {
    @Test
    fun liveUpdatesUsesDedicatedChannelFromAndroid16() {
        assertFalse(TimerNotifications.isLiveUpdatesSupported(Build.VERSION_CODES.VANILLA_ICE_CREAM))
        assertEquals(TimerNotifications.LEGACY_CHANNEL, TimerNotifications.channelIdFor(Build.VERSION_CODES.VANILLA_ICE_CREAM))

        assertTrue(TimerNotifications.isLiveUpdatesSupported(Build.VERSION_CODES.BAKLAVA))
        assertEquals(TimerNotifications.LIVE_CHANNEL, TimerNotifications.channelIdFor(Build.VERSION_CODES.BAKLAVA))
        assertEquals("android.requestPromotedOngoing", TimerNotifications.EXTRA_REQUEST_PROMOTED_ONGOING)
    }

    @Test
    fun parseReadsOptionalStartedLabel() {
        val timer = RunningTimer.parse(
            mapOf(
                "id" to "123e4567-e89b-12d3-a456-426614174000",
                "title" to "阅读",
                "symbol" to "book.closed",
                "color" to "purple",
                "startedAt" to 1_700_000_000_000L,
                "goal" to "读完二十本书",
                "running" to "正在计时",
                "stop" to "结束",
                "started" to "22:10 开始",
            ),
        )
        assertEquals("22:10 开始", timer.started)
        assertEquals("读完二十本书", timer.goal)
    }

    @Test
    fun resolveCopyBuildsLiveUpdateContentForGoalAndPlainTimers() {
        val withGoal = RunningTimer(
            id = "123e4567-e89b-12d3-a456-426614174000",
            title = "阅读",
            symbol = "📚",
            color = "purple",
            startedAt = 1_700_000_000_000L,
            goal = "今年读完二十四本书",
            running = "正在计时",
            stop = "结束",
            started = "22:10 开始",
        )
        assertEquals(
            NotificationCopy(title = "📚 阅读", text = "今年读完二十四本书", subText = "22:10 开始"),
            TimerNotifications.resolveCopy(withGoal, "Timer running"),
        )

        val withoutGoal = withGoal.copy(symbol = "book.closed", goal = null)
        assertEquals(
            NotificationCopy(title = "阅读", text = "22:10 开始", subText = null),
            TimerNotifications.resolveCopy(withoutGoal, "Timer running"),
        )

        val blankTitle = withoutGoal.copy(title = "   ", started = null, running = null)
        val fallbackCopy = TimerNotifications.resolveCopy(blankTitle, "Timer running")
        assertEquals("Timer running", fallbackCopy.title)
        assertEquals("Timer running", fallbackCopy.text)
        assertNull(fallbackCopy.subText)
    }
}
