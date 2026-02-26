package com.brotrainer.monitor

import android.app.usage.UsageStatsManager
import android.content.Context

class ForegroundAppDetector(context: Context) {
    private val usageStatsManager = context.getSystemService(UsageStatsManager::class.java)

    fun getCurrentForegroundPackage(nowMillis: Long): String? {
        val lookbackStart = nowMillis - 15_000L
        val stats = usageStatsManager.queryUsageStats(
            UsageStatsManager.INTERVAL_DAILY,
            lookbackStart,
            nowMillis,
        )
        return stats
            .asSequence()
            .maxByOrNull { it.lastTimeUsed }
            ?.packageName
    }
}
