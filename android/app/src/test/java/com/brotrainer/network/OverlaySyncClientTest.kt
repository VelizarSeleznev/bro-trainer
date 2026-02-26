package com.brotrainer.network

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OverlaySyncClientTest {
    @Test
    fun `overlay trigger event is recognized`() {
        val data = """{"type":"overlay_trigger","trigger_id":"abc"}"""
        assertTrue(OverlaySyncClient.isOverlayTriggerEvent("overlay_trigger", data))
    }

    @Test
    fun `non overlay events are ignored`() {
        val data = """{"type":"done"}"""
        assertFalse(OverlaySyncClient.isOverlayTriggerEvent("daily_status", data))
    }
}
