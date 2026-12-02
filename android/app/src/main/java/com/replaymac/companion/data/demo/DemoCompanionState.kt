package com.replaymac.companion.data.demo

import com.replaymac.companion.data.model.CompanionAudioApp
import com.replaymac.companion.data.model.CompanionClipSummary
import com.replaymac.companion.data.model.CompanionDisplayInfo
import com.replaymac.companion.data.model.CompanionProfileSummary
import com.replaymac.companion.data.model.CompanionStateSnapshot
import com.replaymac.companion.data.model.CompanionVolumeTargets
import java.time.ZoneId
import kotlin.math.max
import kotlin.math.min

/** The save statuses ReplayMac reports. */
object DemoSaveStatus {
    const val IDLE = "idle"
    const val SAVING = "saving"
    const val SAVED = "saved"
    const val FAILED = "failed"
}

/**
 * The pretend Mac behind demo mode: what it is recording, its audio, displays,
 * profiles and clips. Every rule is a pure function returning the next state,
 * with no timers, so the rules can be tested directly; [DemoCompanionSession]
 * supplies the passing time. Anything aimed at an unknown id leaves the state as is.
 */
data class DemoCompanionState(
    val isRecording: Boolean,
    val isSessionRecording: Boolean,
    val saveStatus: String,
    /** What the save in progress will produce, while [saveStatus] is "saving". */
    val pendingSave: DemoClipKind?,
    val pendingSaveDurationOverride: Double? = null,
    val recordingElapsedSeconds: Double,
    val extendedBufferElapsedSeconds: Double,
    val sessionElapsedSeconds: Double,
    val bufferedSeconds: Double,
    val bufferDurationSeconds: Int,
    val longBufferEnabled: Boolean,
    val longBufferDurationSeconds: Int,
    val isMicrophoneMuted: Boolean,
    val microphoneVolume: Double,
    val microphoneGainMax: Double = 4.0,
    val isSystemAudioMuted: Boolean,
    val systemAudioVolume: Double,
    val isCameraOverlayEnabled: Boolean = false,
    val cameraOverlayPosition: String? = "bottomRight",
    val cameraOverlaySize: String? = "medium",
    val showCursorInRecordings: Boolean = true,
    val autoRecordGamesEnabled: Boolean = false,
    val activeGameName: String? = null,
    val audioApps: List<CompanionAudioApp>,
    val displays: List<CompanionDisplayInfo>,
    val profiles: List<CompanionProfileSummary>,
    val recentClips: List<CompanionClipSummary>,
    val nextClipNumber: Int,
    /** The real Mac copies the clip to its clipboard; the demo only remembers which one. */
    val lastCopiedClipId: String? = null,
    /** The real Mac reveals the clip in Finder; the demo only remembers which one. */
    val lastRevealedClipId: String? = null,
    /** Where new clips' filenames get their local time from. */
    val zone: ZoneId,
    /** The atmosphere picked in the Appearance sheet; demo only, so it starts over with each demo. */
    val atmosphereId: String = DemoAtmospheres.DEFAULT_ID
) {
    companion object {
        /** Roughly what a 1080p60 buffer holds in memory per second. */
        const val BUFFER_BYTES_PER_SECOND = 13_700_000L
        const val MAX_RECENT_CLIPS = 10

        /** The demo Mac as it is when the demo starts, [now] being epoch seconds. */
        fun initial(now: Long, zone: ZoneId): DemoCompanionState = DemoCompanionState(
            isRecording = true,
            isSessionRecording = false,
            saveStatus = DemoSaveStatus.IDLE,
            pendingSave = null,
            recordingElapsedSeconds = 754.0,
            extendedBufferElapsedSeconds = 300.0,
            sessionElapsedSeconds = 0.0,
            bufferedSeconds = 30.0,
            bufferDurationSeconds = 30,
            longBufferEnabled = true,
            longBufferDurationSeconds = 300,
            isMicrophoneMuted = false,
            microphoneVolume = 0.8,
            microphoneGainMax = 4.0,
            isSystemAudioMuted = false,
            systemAudioVolume = 1.0,
            audioApps = DemoSampleData.audioApps,
            displays = DemoSampleData.displays,
            profiles = DemoSampleData.profiles,
            recentClips = DemoSampleData.recentClips(now, zone),
            nextClipNumber = DemoSampleData.FIRST_NEW_CLIP_NUMBER,
            zone = zone
        )

        /** "411 MB": whole megabytes, as ReplayMac shows the buffer's memory use. */
        fun formatMemory(bytes: Long): String = "${Math.round(bytes / 1_000_000.0)} MB"
    }

    val bufferMemoryBytes: Long
        get() = (bufferedSeconds * BUFFER_BYTES_PER_SECOND).toLong()

    // ==================== Recording ====================

    /** [seconds] of recording pass: the buffers fill up to their length and the session runs on. */
    fun tick(seconds: Double): DemoCompanionState {
        var next = this
        if (isRecording) {
            next = next.copy(
                recordingElapsedSeconds = recordingElapsedSeconds + seconds,
                bufferedSeconds = min(bufferedSeconds + seconds, bufferDurationSeconds.toDouble()),
                extendedBufferElapsedSeconds = min(
                    extendedBufferElapsedSeconds + seconds,
                    longBufferDurationSeconds.toDouble()
                )
            )
        }
        if (isSessionRecording) {
            next = next.copy(sessionElapsedSeconds = sessionElapsedSeconds + seconds)
        }
        return next
    }

    /** Stopping the buffer throws away what it held; starting it again fills it from empty. */
    fun toggleBuffer(): DemoCompanionState = copy(
        isRecording = !isRecording,
        recordingElapsedSeconds = 0.0,
        bufferedSeconds = 0.0,
        extendedBufferElapsedSeconds = 0.0
    )

    /** Stopping a session of at least a second saves it as a clip. */
    fun toggleSession(now: Long): DemoCompanionState {
        if (!isSessionRecording) return copy(isSessionRecording = true, sessionElapsedSeconds = 0.0)
        val stopped = copy(isSessionRecording = false, sessionElapsedSeconds = 0.0)
        return if (sessionElapsedSeconds >= 1) {
            stopped.addingClip(DemoClipKind.SESSION, sessionElapsedSeconds, now)
        } else {
            stopped
        }
    }

    // ==================== Saving ====================

    fun saveReplay(): DemoCompanionState =
        startSave(DemoClipKind.REPLAY, toSnapshot().canSaveQuickReplay)

    fun saveReplayDuration(durationSeconds: Int): DemoCompanionState {
        val clamped = durationSeconds.coerceAtLeast(1).toDouble()
        val canSave = isRecording && !toSnapshot().isSaveInProgress &&
            (bufferedSeconds >= 1.0 || extendedBufferElapsedSeconds >= 1.0)
        return startSave(DemoClipKind.REPLAY, canSave, durationOverride = clamped)
    }

    fun saveExtendedReplay(): DemoCompanionState =
        startSave(DemoClipKind.EXTENDED_REPLAY, toSnapshot().canSaveExtendedReplay)

    /** Captures a screenshot immediately and prepends it to [recentClips]. */
    fun takeScreenshot(now: Long): DemoCompanionState = addingClip(
        kind = DemoClipKind.SCREENSHOT.wireName,
        filename = DemoClips.filename(DemoClipKind.SCREENSHOT, now, zone),
        duration = null,
        fileSize = DemoClips.SCREENSHOT_FILE_SIZE,
        now = now
    )

    private fun startSave(
        kind: DemoClipKind,
        canSave: Boolean,
        durationOverride: Double? = null
    ): DemoCompanionState = when {
        saveStatus == DemoSaveStatus.SAVING -> this
        !canSave -> copy(saveStatus = DemoSaveStatus.FAILED, pendingSave = null, pendingSaveDurationOverride = null)
        else -> copy(saveStatus = DemoSaveStatus.SAVING, pendingSave = kind, pendingSaveDurationOverride = durationOverride)
    }

    /** The save in progress lands as a new clip of whatever the buffer holds now. */
    fun finishSave(now: Long): DemoCompanionState {
        val kind = pendingSave ?: return this
        if (saveStatus != DemoSaveStatus.SAVING) return this
        val duration = pendingSaveDurationOverride ?: when (kind) {
            DemoClipKind.EXTENDED_REPLAY -> min(extendedBufferElapsedSeconds, longBufferDurationSeconds.toDouble())
            else -> bufferedSeconds
        }
        return copy(
            saveStatus = DemoSaveStatus.SAVED,
            pendingSave = null,
            pendingSaveDurationOverride = null
        ).addingClip(kind, duration, now)
    }

    /** Clears "saved" or "failed". A save still in progress is left alone. */
    fun resetSaveStatus(): DemoCompanionState =
        if (saveStatus == DemoSaveStatus.SAVING) this else copy(saveStatus = DemoSaveStatus.IDLE)

    // ==================== Audio ====================

    fun toggleMicrophone(): DemoCompanionState = copy(isMicrophoneMuted = !isMicrophoneMuted)

    fun toggleSystemAudio(): DemoCompanionState = copy(isSystemAudioMuted = !isSystemAudioMuted)

    fun pushToMute(active: Boolean): DemoCompanionState = copy(isMicrophoneMuted = active)

    // ==================== Camera & Capture ====================

    fun toggleCamera(): DemoCompanionState = copy(isCameraOverlayEnabled = !isCameraOverlayEnabled)

    fun toggleCursor(): DemoCompanionState = copy(showCursorInRecordings = !showCursorInRecordings)

    fun toggleAutoRecordGames(): DemoCompanionState = copy(autoRecordGamesEnabled = !autoRecordGamesEnabled)

    fun setCameraLayout(position: String?, size: String?): DemoCompanionState = copy(
        cameraOverlayPosition = position ?: cameraOverlayPosition,
        cameraOverlaySize = size ?: cameraOverlaySize
    )

    fun setVolume(target: String, volume: Double): DemoCompanionState {
        return when (target) {
            CompanionVolumeTargets.MICROPHONE ->
                copy(microphoneVolume = volume.coerceIn(0.0, maxOf(1.0, microphoneGainMax)))
            CompanionVolumeTargets.SYSTEM_AUDIO ->
                copy(systemAudioVolume = volume.coerceIn(0.0, 1.0))
            else -> this
        }
    }

    fun toggleAppMute(bundleId: String): DemoCompanionState {
        if (audioApps.none { it.bundleId == bundleId }) return this
        return copy(audioApps = audioApps.map { if (it.bundleId == bundleId) it.copy(isMuted = !it.isMuted) else it })
    }

    fun unmuteAllApps(): DemoCompanionState = copy(audioApps = audioApps.map { it.copy(isMuted = false) })

    // ==================== Capture setup ====================

    fun selectDisplay(displayId: String): DemoCompanionState {
        if (displays.none { it.id == displayId }) return this
        return copy(displays = displays.map { it.copy(isActive = it.id == displayId) })
    }

    fun applyProfile(profileId: String): DemoCompanionState {
        if (profiles.none { it.id == profileId }) return this
        return copy(profiles = profiles.map { it.copy(isActive = it.id == profileId) })
    }

    // ==================== Clips ====================

    fun deleteClip(clipId: String): DemoCompanionState {
        if (clip(clipId) == null) return this
        return copy(recentClips = recentClips.filterNot { it.id == clipId })
    }

    /** Stands in for saving a trim in ReplayCap's editor: a new clip, half as long, at the top. */
    fun trimClip(clipId: String, now: Long): DemoCompanionState {
        val original = clip(clipId) ?: return this
        if (original.isScreenshot) return this
        val duration = max(1L, Math.round((original.duration ?: 0.0) / 2)).toDouble()
        return addingClip(
            kind = original.kind,
            filename = DemoClips.trimmedFilename(original.filename),
            duration = duration,
            fileSize = (original.fileSize ?: 0L) / 2,
            now = now
        )
    }

    fun copyClip(clipId: String): DemoCompanionState =
        if (clip(clipId) == null) this else copy(lastCopiedClipId = clipId)

    fun revealClip(clipId: String): DemoCompanionState =
        if (clip(clipId) == null) this else copy(lastRevealedClipId = clipId)

    fun toggleClipFavorite(clipId: String): DemoCompanionState {
        if (clip(clipId) == null) return this
        return copy(
            recentClips = recentClips.map {
                if (it.id == clipId) it.copy(isFavorite = !it.isFavorite) else it
            }
        )
    }

    fun updateClipMetadata(
        clipId: String,
        isFavorite: Boolean? = null,
        tags: List<String>? = null,
        note: String? = null
    ): DemoCompanionState {
        if (clip(clipId) == null) return this
        return copy(
            recentClips = recentClips.map {
                if (it.id == clipId) {
                    it.copy(
                        isFavorite = isFavorite ?: it.isFavorite,
                        tags = tags ?: it.tags,
                        note = note ?: it.note
                    )
                } else {
                    it
                }
            }
        )
    }

    fun renameClip(clipId: String, newName: String): DemoCompanionState {
        val target = clip(clipId) ?: return this
        val sanitized = newName.trim().replace("/", "-").replace(":", "-")
        if (sanitized.isEmpty()) return this
        val ext = if (target.isScreenshot) ".png" else ".mp4"
        val finalName = if (sanitized.endsWith(ext, ignoreCase = true)) sanitized else "$sanitized$ext"
        return copy(
            recentClips = recentClips.map {
                if (it.id == clipId) it.copy(filename = finalName) else it
            }
        )
    }

    fun clip(clipId: String): CompanionClipSummary? = recentClips.firstOrNull { it.id == clipId }

    private fun addingClip(kind: DemoClipKind, duration: Double, now: Long): DemoCompanionState = addingClip(
        kind = kind.wireName,
        filename = DemoClips.filename(kind, now, zone),
        duration = duration,
        fileSize = DemoClips.fileSize(duration),
        now = now
    )

    /** Newest first, keeping only the latest [MAX_RECENT_CLIPS] like ReplayMac's recent list. */
    private fun addingClip(kind: String, filename: String, duration: Double?, fileSize: Long, now: Long): DemoCompanionState {
        val clip = CompanionClipSummary(
            id = "demo-clip-$nextClipNumber",
            filename = filename,
            kind = kind,
            savedAt = now.toDouble(),
            duration = duration,
            fileSize = fileSize,
            hasThumbnail = true
        )
        return copy(
            recentClips = (listOf(clip) + recentClips).take(MAX_RECENT_CLIPS),
            nextClipNumber = nextClipNumber + 1
        )
    }

    // ==================== Appearance ====================

    /** Wears another of ReplayMac's atmospheres; an unknown id changes nothing. */
    fun selectAtmosphere(id: String): DemoCompanionState =
        if (DemoAtmospheres.find(id) == null) this else copy(atmosphereId = id)

    // ==================== Snapshot ====================

    /** The state as the Mac would send it. */
    fun toSnapshot(): CompanionStateSnapshot = CompanionStateSnapshot(
        isRecording = isRecording,
        isSessionRecording = isSessionRecording,
        saveStatus = saveStatus,
        recordingElapsedSeconds = recordingElapsedSeconds,
        extendedBufferElapsedSeconds = extendedBufferElapsedSeconds,
        sessionElapsedSeconds = sessionElapsedSeconds,
        bufferedSeconds = bufferedSeconds,
        bufferDurationSeconds = bufferDurationSeconds,
        bufferMemoryBytes = bufferMemoryBytes,
        bufferMemoryFormatted = formatMemory(bufferMemoryBytes),
        longBufferEnabled = longBufferEnabled,
        longBufferDurationSeconds = longBufferDurationSeconds,
        capturedDisplayName = displays.firstOrNull { it.isActive }?.name,
        isUsingFallbackDisplay = false,
        isMicrophoneEnabled = true,
        isMicrophoneMuted = isMicrophoneMuted,
        isSystemAudioEnabled = true,
        isSystemAudioMuted = isSystemAudioMuted,
        microphoneVolume = microphoneVolume.coerceIn(0.0, 1.0),
        microphoneGain = microphoneVolume,
        microphoneGainMax = microphoneGainMax,
        systemAudioVolume = systemAudioVolume,
        perAppAudioEnabled = false,
        isCameraOverlayEnabled = isCameraOverlayEnabled,
        // The demo Mac has Camera Overlay and Screenshot switched on, so both tiles are there to try.
        isCameraOverlayAvailable = true,
        isScreenshotAvailable = true,
        isExtendedReplayAvailable = true,
        isSessionRecordingAvailable = true,
        isAudioMixingAvailable = true,
        isQuickSavePresetsAvailable = true,
        isCaptureProfilesAvailable = true,
        isAutoRecordGamesAvailable = true,
        autoRecordGamesEnabled = autoRecordGamesEnabled,
        activeGameName = activeGameName,
        showCursorInRecordings = showCursorInRecordings,
        cameraOverlayPosition = cameraOverlayPosition,
        cameraOverlaySize = cameraOverlaySize,
        audioApps = audioApps,
        displays = displays,
        profiles = profiles,
        recentClips = recentClips,
        theme = DemoAtmospheres.find(atmosphereId)?.theme
    )
}
