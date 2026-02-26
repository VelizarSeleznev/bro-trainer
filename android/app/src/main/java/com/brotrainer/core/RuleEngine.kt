package com.brotrainer.core

data class RuleConfig(
    val thresholdMinutes: Int = 35,
    val cooldownMinutes: Int = 20,
)

data class RuleState(
    val distractingMinutes: Int,
    val inCooldown: Boolean,
    val workoutDone: Boolean,
    val snoozedUntilEpochMillis: Long?,
    val nowEpochMillis: Long,
)

object RuleEngine {
    fun shouldIntervene(config: RuleConfig, state: RuleState): Boolean {
        if (state.workoutDone) return false
        if (state.inCooldown) return false
        if (state.snoozedUntilEpochMillis != null && state.nowEpochMillis < state.snoozedUntilEpochMillis) return false
        return state.distractingMinutes >= config.thresholdMinutes
    }
}
