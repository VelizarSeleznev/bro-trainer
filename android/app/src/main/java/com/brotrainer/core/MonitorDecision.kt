package com.brotrainer.core

object MonitorDecision {
    fun shouldLaunchOverlay(
        config: RuleConfig,
        distractingMinutes: Int,
        lastInterventionEpochMillis: Long?,
        snoozedUntilEpochMillis: Long?,
        nowEpochMillis: Long,
    ): Boolean {
        val inCooldown = if (lastInterventionEpochMillis == null) {
            false
        } else {
            nowEpochMillis - lastInterventionEpochMillis < config.cooldownMinutes * 60_000L
        }

        return RuleEngine.shouldIntervene(
            config,
            RuleState(
                distractingMinutes = distractingMinutes,
                inCooldown = inCooldown,
                workoutDone = false,
                snoozedUntilEpochMillis = snoozedUntilEpochMillis,
                nowEpochMillis = nowEpochMillis,
            )
        )
    }
}
