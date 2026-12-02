package com.replaymac.companion

import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.CompanionTelemetryTick
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.system.connectedNotificationStateFor
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BatteryOptimizationTest {

    @Test
    fun telemetryEmitsWhileQuickBufferIsFillingAndSkipsOnceFull() {
        val filling = CompanionStateSnapshot(
            isRecording = true,
            recordingElapsedSeconds = 10.0,
            bufferedSeconds = 10.0,
            bufferDurationSeconds = 30,
            bufferMemoryFormatted = "45 MB"
        )
        assertTrue(
            filling.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 11.0,
                    bufferedSeconds = 11.0,
                    bufferMemoryFormatted = "45 MB"
                )
            )
        )

        // Crossing the 1.0s threshold enables Save Replay even if integer seconds didn't change yet
        val justStarted = CompanionStateSnapshot(
            isRecording = true,
            recordingElapsedSeconds = 0.4,
            bufferedSeconds = 0.4,
            bufferDurationSeconds = 30,
            bufferMemoryFormatted = "2 MB"
        )
        assertTrue(
            justStarted.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 1.0,
                    bufferedSeconds = 1.0,
                    bufferMemoryFormatted = "2 MB"
                )
            )
        )

        // Reaching full cap transitions "Filling…" to "Ready"
        val almostFull = CompanionStateSnapshot(
            isRecording = true,
            recordingElapsedSeconds = 29.4,
            bufferedSeconds = 29.4,
            bufferDurationSeconds = 30,
            bufferMemoryFormatted = "120 MB"
        )
        assertTrue(
            almostFull.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 30.2,
                    bufferedSeconds = 30.2,
                    bufferMemoryFormatted = "120 MB"
                )
            )
        )

        // Steady-state full buffer: elapsed climbs and bufferedSeconds jitters above cap, nothing visible changes
        val full = almostFull.applying(
            CompanionTelemetryTick(
                recordingElapsedSeconds = 30.2,
                bufferedSeconds = 30.2,
                bufferMemoryFormatted = "120 MB"
            )
        )
        assertFalse(
            full.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 31.2,
                    bufferedSeconds = 31.5,
                    bufferMemoryFormatted = "120 MB"
                )
            )
        )

        // Memory label changing still updates the UI
        assertTrue(
            full.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 35.2,
                    bufferedSeconds = 31.1,
                    bufferMemoryFormatted = "124 MB"
                )
            )
        )
    }

    @Test
    fun telemetryEmitsForExtendedBufferAndSessionRecording() {
        val extendedFilling = CompanionStateSnapshot(
            isRecording = true,
            longBufferEnabled = true,
            bufferDurationSeconds = 30,
            longBufferDurationSeconds = 300,
            recordingElapsedSeconds = 45.0,
            bufferedSeconds = 31.0,
            extendedBufferElapsedSeconds = 45.0,
            bufferMemoryFormatted = "120 MB"
        )
        assertTrue(
            extendedFilling.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 46.0,
                    bufferedSeconds = 31.2,
                    extendedBufferElapsedSeconds = 46.0,
                    bufferMemoryFormatted = "120 MB"
                )
            )
        )

        val extendedFull = extendedFilling.copy(
            recordingElapsedSeconds = 301.0,
            extendedBufferElapsedSeconds = 301.0
        )
        assertFalse(
            extendedFull.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 302.0,
                    bufferedSeconds = 30.9,
                    extendedBufferElapsedSeconds = 302.0,
                    bufferMemoryFormatted = "120 MB"
                )
            )
        )

        val session = extendedFull.copy(
            isSessionRecording = true,
            sessionElapsedSeconds = 12.0
        )
        assertTrue(
            session.hasVisibleTelemetryChange(
                CompanionTelemetryTick(
                    recordingElapsedSeconds = 303.0,
                    bufferedSeconds = 31.0,
                    extendedBufferElapsedSeconds = 303.0,
                    sessionElapsedSeconds = 13.0,
                    bufferMemoryFormatted = "120 MB"
                )
            )
        )
    }

    @Test
    fun notificationStateIgnoresTelemetryTicksAndTracksVisibleChanges() {
        val conn = ConnectionState.Connected(
            serverName = "Alex's Mac",
            serverVersion = "2.0",
            host = "192.168.1.10",
            port = 7375
        )
        val snap1 = CompanionStateSnapshot(
            isRecording = true,
            recordingElapsedSeconds = 10.0,
            bufferedSeconds = 10.0,
            bufferMemoryFormatted = "40 MB",
            isMicrophoneMuted = false
        )
        val snap2 = snap1.applying(
            CompanionTelemetryTick(
                recordingElapsedSeconds = 11.0,
                bufferedSeconds = 11.0,
                bufferMemoryFormatted = "44 MB"
            )
        )

        val state1 = connectedNotificationStateFor(conn, snap1)
        val state2 = connectedNotificationStateFor(conn, snap2)
        assertEquals(state1, state2)

        val mutedState = connectedNotificationStateFor(conn, snap1.copy(isMicrophoneMuted = true))
        assertNotEquals(state1, mutedState)

        val stoppedState = connectedNotificationStateFor(conn, snap1.copy(isRecording = false))
        assertNotEquals(state1, stoppedState)

        assertNull(connectedNotificationStateFor(ConnectionState.Disconnected, snap1))
    }
}
