package com.brotrainer.core

import org.junit.Assert.assertEquals
import org.junit.Test

class DistractionTrackerTest {
    @Test
    fun `accumulates only distracting samples`() {
        val tracker = DistractionTracker()

        tracker.recordSample(intervalMillis = 30_000L, isDistracting = true)
        tracker.recordSample(intervalMillis = 30_000L, isDistracting = false)
        tracker.recordSample(intervalMillis = 90_000L, isDistracting = true)

        assertEquals(2, tracker.distractingMinutes())
    }

    @Test
    fun `reset clears accumulated time`() {
        val tracker = DistractionTracker()

        tracker.recordSample(intervalMillis = 120_000L, isDistracting = true)
        tracker.reset()

        assertEquals(0, tracker.distractingMinutes())
    }
}
