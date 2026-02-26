package com.brotrainer.core

class DistractionTracker {
    private var distractingMillis: Long = 0

    fun recordSample(intervalMillis: Long, isDistracting: Boolean) {
        if (!isDistracting || intervalMillis <= 0L) return
        distractingMillis += intervalMillis
    }

    fun distractingMinutes(): Int = (distractingMillis / 60_000L).toInt()

    fun reset() {
        distractingMillis = 0
    }
}
