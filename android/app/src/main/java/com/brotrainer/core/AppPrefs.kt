package com.brotrainer.core

import android.content.Context

private const val PREFS_NAME = "bro_trainer_prefs"
private const val KEY_SNOOZED_UNTIL_EPOCH_MS = "snoozed_until_epoch_ms"
private const val KEY_DEVICE_ID = "device_id"

class AppPrefs(context: Context) {
    private val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun getSnoozedUntilEpochMillis(): Long? {
        val value = prefs.getLong(KEY_SNOOZED_UNTIL_EPOCH_MS, -1L)
        return if (value <= 0L) null else value
    }

    fun setSnoozedUntilEpochMillis(epochMillis: Long?) {
        prefs.edit().apply {
            if (epochMillis == null) {
                remove(KEY_SNOOZED_UNTIL_EPOCH_MS)
            } else {
                putLong(KEY_SNOOZED_UNTIL_EPOCH_MS, epochMillis)
            }
        }.apply()
    }

    fun getOrCreateDeviceId(): String {
        val current = prefs.getString(KEY_DEVICE_ID, null)
        if (!current.isNullOrBlank()) {
            return current
        }
        val generated = java.util.UUID.randomUUID().toString()
        prefs.edit().putString(KEY_DEVICE_ID, generated).apply()
        return generated
    }
}
