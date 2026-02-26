package com.brotrainer.core

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MonitorDecisionTest {
    private val config = RuleConfig(thresholdMinutes = 20, cooldownMinutes = 10)

    @Test
    fun `returns false inside cooldown window`() {
        val now = 1_000_000L
        val shouldLaunch = MonitorDecision.shouldLaunchOverlay(
            config = config,
            distractingMinutes = 40,
            lastInterventionEpochMillis = now - 60_000L,
            snoozedUntilEpochMillis = null,
            nowEpochMillis = now,
        )

        assertFalse(shouldLaunch)
    }

    @Test
    fun `returns true when threshold reached after cooldown`() {
        val now = 1_000_000L
        val shouldLaunch = MonitorDecision.shouldLaunchOverlay(
            config = config,
            distractingMinutes = 25,
            lastInterventionEpochMillis = now - 700_000L,
            snoozedUntilEpochMillis = null,
            nowEpochMillis = now,
        )

        assertTrue(shouldLaunch)
    }
}
