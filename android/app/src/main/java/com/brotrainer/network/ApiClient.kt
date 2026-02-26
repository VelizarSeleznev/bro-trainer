package com.brotrainer.network

import java.net.HttpURLConnection
import java.net.URL
import java.time.LocalDate

interface HttpPoster {
    fun postJson(url: String, body: String): Int
}

class UrlConnectionPoster : HttpPoster {
    override fun postJson(url: String, body: String): Int {
        val conn = URL(url).openConnection() as HttpURLConnection
        conn.connectTimeout = 3_000
        conn.readTimeout = 5_000
        conn.requestMethod = "POST"
        conn.setRequestProperty("Content-Type", "application/json")
        conn.doOutput = true
        conn.outputStream.use { it.write(body.toByteArray()) }
        val code = conn.responseCode
        val stream = if (code in 200..299) conn.inputStream else conn.errorStream
        stream?.use { it.readBytes() }
        conn.disconnect()
        return code
    }
}

class ApiClient(
    private val baseUrl: String = "http://seggver:18080",
    private val poster: HttpPoster = UrlConnectionPoster(),
) {
    fun markDone(source: String = "android"): Int {
        val body = """{"date":"${LocalDate.now()}","source":"$source"}"""
        return poster.postJson("$baseUrl/v1/daily-status/done", body)
    }

    fun snooze(minutes: Int = 15, source: String = "android"): Int {
        val body = """{"date":"${LocalDate.now()}","source":"$source","minutes":$minutes}"""
        return poster.postJson("$baseUrl/v1/daily-status/snooze", body)
    }

    fun recordInterventionShown(reason: String = "threshold_reached", action: String = "shown"): Int {
        val now = java.time.Instant.now().toString()
        val body = """{"device_id":"android-device","triggered_at":"$now","reason":"$reason","action":"$action"}"""
        return poster.postJson("$baseUrl/v1/interventions/events", body)
    }

    fun broadcastTestOverlay(deviceId: String, platform: String = "android"): Int {
        val body = """{"device_id":"$deviceId","platform":"$platform"}"""
        return poster.postJson("$baseUrl/v1/interventions/broadcast-test", body)
    }
}
