package com.brotrainer.core

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class RuleEngineTest {
    private val config = RuleConfig(thresholdMinutes = 35, cooldownMinutes = 20)

    @Test
    fun `intervenes when threshold reached and no blockers`() {
        val result = RuleEngine.shouldIntervene(
            config,
            RuleState(
                distractingMinutes = 35,
                inCooldown = false,
                workoutDone = false,
                snoozedUntilEpochMillis = null,
                nowEpochMillis = 1_000L,
            )
        )

        assertTrue(result)
    }

    @Test
    fun `does not intervene during cooldown`() {
        val result = RuleEngine.shouldIntervene(
            config,
            RuleState(
                distractingMinutes = 80,
                inCooldown = true,
                workoutDone = false,
                snoozedUntilEpochMillis = null,
                nowEpochMillis = 1_000L,
            )
        )

        assertFalse(result)
    }

    @Test
    fun `does not intervene while snoozed`() {
        val result = RuleEngine.shouldIntervene(
            config,
            RuleState(
                distractingMinutes = 80,
                inCooldown = false,
                workoutDone = false,
                snoozedUntilEpochMillis = 2_000L,
                nowEpochMillis = 1_000L,
            )
        )

        assertFalse(result)
    }
}
