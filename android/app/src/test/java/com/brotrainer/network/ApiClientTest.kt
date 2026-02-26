package com.brotrainer.network

import org.junit.Assert.assertTrue
import org.junit.Test

class ApiClientTest {
    @Test
    fun `markDone posts done endpoint with source`() {
        val recorder = RecordingPoster()
        val api = ApiClient(baseUrl = "http://localhost:18080", poster = recorder)

        api.markDone("android")

        assertTrue(recorder.lastUrl.endsWith("/v1/daily-status/done"))
        assertTrue(recorder.lastBody.contains("\"source\":\"android\""))
        assertTrue(recorder.lastBody.contains("\"date\":\""))
    }

    @Test
    fun `snooze posts snooze endpoint with minutes`() {
        val recorder = RecordingPoster()
        val api = ApiClient(baseUrl = "http://localhost:18080", poster = recorder)

        api.snooze(minutes = 15, source = "android")

        assertTrue(recorder.lastUrl.endsWith("/v1/daily-status/snooze"))
        assertTrue(recorder.lastBody.contains("\"minutes\":15"))
    }

    @Test
    fun `broadcast test overlay posts endpoint with device id and platform`() {
        val recorder = RecordingPoster()
        val api = ApiClient(baseUrl = "http://localhost:18080", poster = recorder)

        api.broadcastTestOverlay(deviceId = "android-device-1", platform = "android")

        assertTrue(recorder.lastUrl.endsWith("/v1/interventions/broadcast-test"))
        assertTrue(recorder.lastBody.contains("\"device_id\":\"android-device-1\""))
        assertTrue(recorder.lastBody.contains("\"platform\":\"android\""))
    }

    private class RecordingPoster : HttpPoster {
        var lastUrl: String = ""
        var lastBody: String = ""

        override fun postJson(url: String, body: String): Int {
            lastUrl = url
            lastBody = body
            return 200
        }
    }
}
