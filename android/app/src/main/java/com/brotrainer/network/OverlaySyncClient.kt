package com.brotrainer.network

import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.net.URLEncoder
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class OverlaySyncClient(
    private val baseUrl: String = "http://seggver:18080",
    private val deviceId: String,
    private val onOverlayTrigger: () -> Unit,
    private val onError: (Throwable) -> Unit = {},
) {
    private val executor = Executors.newSingleThreadExecutor()
    @Volatile private var running = false
    @Volatile private var connection: HttpURLConnection? = null

    fun start() {
        if (running) return
        running = true
        executor.execute { listenLoop() }
    }

    fun stop() {
        running = false
        connection?.disconnect()
        executor.shutdownNow()
    }

    private fun listenLoop() {
        var backoffMillis = 1_000L
        while (running) {
            try {
                openAndConsume()
                backoffMillis = 1_000L
            } catch (t: Throwable) {
                if (!running) break
                onError(t)
                Thread.sleep(backoffMillis)
                backoffMillis = (backoffMillis * 2).coerceAtMost(15_000L)
            }
        }
    }

    private fun openAndConsume() {
        val encodedDeviceId = URLEncoder.encode(deviceId, StandardCharsets.UTF_8)
        val streamUrl = "$baseUrl/v1/stream?device_id=$encodedDeviceId"
        val conn = (URL(streamUrl).openConnection() as HttpURLConnection).apply {
            connectTimeout = 3_000
            readTimeout = 65_000
            requestMethod = "GET"
            setRequestProperty("Accept", "text/event-stream")
        }
        connection = conn
        conn.connect()

        BufferedReader(InputStreamReader(conn.inputStream)).use { reader ->
            var eventName = "message"
            val dataBuilder = StringBuilder()
            while (running) {
                val line = reader.readLine() ?: break
                when {
                    line.startsWith("event:") -> {
                        eventName = line.substringAfter("event:").trim()
                    }
                    line.startsWith("data:") -> {
                        if (dataBuilder.isNotEmpty()) dataBuilder.append('\n')
                        dataBuilder.append(line.substringAfter("data:").trim())
                    }
                    line.isBlank() -> {
                        maybeHandleEvent(eventName, dataBuilder.toString())
                        eventName = "message"
                        dataBuilder.clear()
                    }
                }
            }
        }
    }

    private fun maybeHandleEvent(eventName: String, data: String) {
        if (isOverlayTriggerEvent(eventName, data)) {
            onOverlayTrigger()
        }
    }

    companion object {
        internal fun isOverlayTriggerEvent(eventName: String, data: String): Boolean {
            if (eventName != "overlay_trigger") return false
            val compact = data.replace("\\s".toRegex(), "")
            return compact.contains("\"type\":\"overlay_trigger\"")
        }
    }
}
