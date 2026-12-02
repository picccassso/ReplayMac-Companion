package com.replaymac.companion.data.model

import kotlinx.serialization.Serializable

@Serializable
public data class CompanionClientMessage(
    val type: String,
    val deviceId: String? = null,
    val deviceName: String? = null,
    val clientVersion: String? = null,
    val action: String? = null,
    val clipId: String? = null,
    val protocolVersion: Int? = null,
    val proof: String? = null,
    val bundleId: String? = null,
    val target: String? = null,
    val volume: Double? = null,
    val displayId: String? = null,
    val profileId: String? = null,
    val durationSeconds: Int? = null,
    val isFavorite: Boolean? = null,
    val tags: List<String>? = null,
    val note: String? = null,
    val newName: String? = null,
    val position: String? = null,
    val size: String? = null,
    val active: Boolean? = null
) {
    companion object {
        fun hello(deviceId: String, deviceName: String, clientVersion: String = "1.0.0"): CompanionClientMessage {
            return CompanionClientMessage(
                type = "hello",
                deviceId = deviceId,
                deviceName = deviceName,
                clientVersion = clientVersion,
                protocolVersion = CompanionProtocol.VERSION
            )
        }

        /** The answer to an auth_challenge. A null [proof] asks the Mac to fall back to approval on screen. */
        fun authProof(proof: String?): CompanionClientMessage {
            return CompanionClientMessage(type = "auth_proof", proof = proof)
        }

        fun action(actionName: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "action",
                action = actionName
            )
        }

        fun saveReplayDuration(durationSeconds: Int): CompanionClientMessage {
            return CompanionClientMessage(
                type = "save_replay_duration",
                action = "save_replay_duration",
                durationSeconds = durationSeconds
            )
        }

        fun subscribeAudioLevels(): CompanionClientMessage {
            return CompanionClientMessage(type = "subscribe_audio_levels")
        }

        fun unsubscribeAudioLevels(): CompanionClientMessage {
            return CompanionClientMessage(type = "unsubscribe_audio_levels")
        }

        fun getThumbnail(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "get_thumbnail",
                action = "get_thumbnail",
                clipId = clipId
            )
        }

        fun revealClip(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "reveal_clip",
                action = "reveal_clip",
                clipId = clipId
            )
        }

        fun deleteClip(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "delete_clip",
                action = "delete_clip",
                clipId = clipId
            )
        }

        fun trimClip(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "trim_clip",
                action = "trim_clip",
                clipId = clipId
            )
        }

        fun copyClip(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "copy_clip",
                action = "copy_clip",
                clipId = clipId
            )
        }

        fun toggleClipFavorite(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "toggle_clip_favorite",
                clipId = clipId
            )
        }

        fun updateClipMetadata(
            clipId: String,
            isFavorite: Boolean? = null,
            tags: List<String>? = null,
            note: String? = null
        ): CompanionClientMessage {
            return CompanionClientMessage(
                type = "update_clip_metadata",
                clipId = clipId,
                isFavorite = isFavorite,
                tags = tags,
                note = note
            )
        }

        fun renameClip(clipId: String, newName: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "rename_clip",
                clipId = clipId,
                newName = newName
            )
        }

        fun requestClipMedia(clipId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "request_clip_media",
                clipId = clipId
            )
        }

        fun setVolume(target: String, volume: Double, maxVolume: Double? = null): CompanionClientMessage {
            val upper = maxVolume ?: if (target == CompanionVolumeTargets.MICROPHONE) 4.0 else 1.0
            return CompanionClientMessage(
                type = "set_volume",
                action = "set_volume",
                target = target,
                volume = volume.coerceIn(0.0, maxOf(1.0, upper))
            )
        }

        fun toggleAppMute(bundleId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "toggle_app_mute",
                action = "toggle_app_mute",
                bundleId = bundleId
            )
        }

        fun unmuteAllApps(): CompanionClientMessage {
            return CompanionClientMessage(
                type = "unmute_all_apps",
                action = "unmute_all_apps"
            )
        }

        fun selectDisplay(displayId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "select_display",
                action = "select_display",
                displayId = displayId
            )
        }

        fun applyProfile(profileId: String): CompanionClientMessage {
            return CompanionClientMessage(
                type = "apply_profile",
                action = "apply_profile",
                profileId = profileId
            )
        }

        fun setCameraLayout(position: String? = null, size: String? = null): CompanionClientMessage {
            return CompanionClientMessage(
                type = "set_camera_layout",
                position = position,
                size = size
            )
        }

        fun pushToMute(active: Boolean): CompanionClientMessage {
            return CompanionClientMessage(
                type = "push_to_mute",
                active = active
            )
        }
    }
}

object CompanionProtocol {
    const val VERSION = 2
}

object CompanionActions {
    const val SAVE_REPLAY = "saveReplay"
    const val TAKE_SCREENSHOT = "takeScreenshot"
    const val SAVE_EXTENDED_REPLAY = "saveExtendedReplay"
    const val TOGGLE_BUFFER = "toggleBuffer"
    const val TOGGLE_SESSION = "toggleSession"
    const val TOGGLE_MICROPHONE = "toggleMicrophone"
    const val TOGGLE_SYSTEM_AUDIO = "toggleSystemAudio"
    const val TOGGLE_CAMERA = "toggleCamera"
    const val TOGGLE_CURSOR = "toggleCursor"
    const val TOGGLE_AUTO_RECORD_GAMES = "toggleAutoRecordGames"
}

/** The `target` of a set_volume message. */
object CompanionVolumeTargets {
    const val MICROPHONE = "microphone"
    const val SYSTEM_AUDIO = "systemAudio"
}

@Serializable
data class CompanionAuthResponse(
    val type: String = "auth_response",
    val status: String, // "approved", "pending", "denied"
    val serverName: String = "ReplayMac",
    val serverVersion: String = "1.0",
    /** Stable identity of the Mac, the same on every network. Missing from older ReplayMac builds. */
    val serverId: String? = null,
    /** The friendly name of the paired device assigned or confirmed by the Mac. */
    val deviceName: String? = null,
    /** On "pending": the code ReplayMac shows next to Allow, so the user can check it's this phone. */
    val pairingCode: String? = null,
    /** On "approved", only right after the user clicked Allow: the secret that proves this phone next time. */
    val pairingSecret: String? = null,
    /** On "denied": "user_denied", "revoked" or "invalid_proof". */
    val reason: String? = null
)

/** Sent after hello when the Mac already knows this phone; answered with an auth_proof. */
@Serializable
data class CompanionAuthChallenge(
    val type: String = "auth_challenge",
    val nonce: String,
    val serverId: String,
    val serverName: String = "ReplayMac",
    val serverVersion: String = "1.0"
)

@Serializable
data class CompanionClipSummary(
    val id: String,
    val filename: String,
    val kind: String = "replay", // "replay", "session", "extended", "screenshot"
    val savedAt: Double = 0.0,
    val duration: Double? = null,
    val fileSize: Long? = null,
    val hasThumbnail: Boolean = false,
    val isFavorite: Boolean = false,
    val tags: List<String> = emptyList(),
    val note: String = ""
) {
    val isScreenshot: Boolean
        get() = kind.trim().equals("screenshot", ignoreCase = true)
}

@Serializable
data class CompanionAudioApp(
    val bundleId: String,
    val name: String,
    val isMuted: Boolean = false,
    val isRunning: Boolean = true,
    val iconBase64: String? = null
)

@Serializable
data class CompanionDisplayInfo(
    val id: String,
    val name: String,
    val isActive: Boolean = false,
    val isConnected: Boolean = true
)

@Serializable
data class CompanionProfileSummary(
    val id: String,
    val name: String,
    val summary: String = "",
    val isActive: Boolean = false
)

@Serializable
data class CompanionStateSnapshot(
    val type: String = "state_snapshot",
    val isRecording: Boolean = false,
    val isSessionRecording: Boolean = false,
    val saveStatus: String = "idle",
    val recordingElapsedSeconds: Double = 0.0,
    val extendedBufferElapsedSeconds: Double = 0.0,
    val sessionElapsedSeconds: Double = 0.0,
    val bufferedSeconds: Double = 0.0,
    val bufferDurationSeconds: Int = 30,
    val bufferMemoryBytes: Long = 0,
    val bufferMemoryFormatted: String = "0 MB",
    val longBufferEnabled: Boolean = false,
    val longBufferDurationSeconds: Int = 300,
    val capturedDisplayName: String? = null,
    /** The chosen display was unavailable, so the Mac is capturing another one. */
    val isUsingFallbackDisplay: Boolean = false,
    val isMicrophoneEnabled: Boolean = false,
    val isMicrophoneMuted: Boolean = false,
    val isSystemAudioEnabled: Boolean = true,
    val isSystemAudioMuted: Boolean = false,
    val microphoneVolume: Double = 1.0,
    val microphoneGain: Double = microphoneVolume,
    val microphoneGainMax: Double = 1.0,
    val systemAudioVolume: Double = 1.0,
    val perAppAudioEnabled: Boolean = false,
    /** Whether the Mac is adding the camera to recordings. Absent from Macs that predate the camera overlay; read as off. */
    val isCameraOverlayEnabled: Boolean = false,
    /**
     * Whether Camera Overlay is switched on in the Mac's Customise Features.
     * The Mac ignores the camera toggle otherwise, so the camera control is
     * only shown when this is true. Absent from older Macs; read as false.
     */
    val isCameraOverlayAvailable: Boolean = false,
    /** Whether Screenshot capture is available on the connected Mac. Absent from older builds; read as false. */
    val isScreenshotAvailable: Boolean = false,
    val isExtendedReplayAvailable: Boolean = true,
    val isSessionRecordingAvailable: Boolean = true,
    val isAudioMixingAvailable: Boolean = true,
    val isQuickSavePresetsAvailable: Boolean = true,
    val isCaptureProfilesAvailable: Boolean = true,
    val isAutoRecordGamesAvailable: Boolean = false,
    val autoRecordGamesEnabled: Boolean = false,
    val activeGameName: String? = null,
    val showCursorInRecordings: Boolean = true,
    val cameraOverlayPosition: String? = null,
    val cameraOverlaySize: String? = null,
    val warnings: List<String> = emptyList(),
    val audioApps: List<CompanionAudioApp> = emptyList(),
    val displays: List<CompanionDisplayInfo> = emptyList(),
    val profiles: List<CompanionProfileSummary> = emptyList(),
    val recentClips: List<CompanionClipSummary> = emptyList(),
    /** The Mac's look; null from a ReplayMac build that doesn't share it. */
    val theme: CompanionTheme? = null
) {
    val isSaveInProgress: Boolean
        get() = saveStatus.equals("saving", ignoreCase = true) || saveStatus.equals("busy", ignoreCase = true)

    val isSaveSuccess: Boolean
        get() = saveStatus.equals("saved", ignoreCase = true)

    val isSaveFailed: Boolean
        get() = saveStatus.equals("failed", ignoreCase = true)

    val canSaveQuickReplay: Boolean
        get() = isRecording && bufferedSeconds >= 1.0 && !isSaveInProgress

    val canSaveExtendedReplay: Boolean
        get() = isRecording && longBufferEnabled && !isSaveInProgress

    val mutedAudioAppsCount: Int
        get() = if (isSystemAudioEnabled && !perAppAudioEnabled) audioApps.count { it.isMuted } else 0

    val activeDisplayName: String?
        get() = displays.firstOrNull { it.isActive }?.name ?: capturedDisplayName

    val activeProfileName: String?
        get() = profiles.firstOrNull { it.isActive }?.name

    val hasCaptureSetupOptions: Boolean
        get() = displays.isNotEmpty() ||
            (isCaptureProfilesAvailable && profiles.isNotEmpty()) ||
            isAutoRecordGamesAvailable ||
            isCameraOverlayAvailable

    /** This state with a telemetry tick's timers and buffer figures; everything else, the theme included, is kept. */
    fun applying(tick: CompanionTelemetryTick): CompanionStateSnapshot = copy(
        recordingElapsedSeconds = tick.recordingElapsedSeconds,
        extendedBufferElapsedSeconds = tick.extendedBufferElapsedSeconds,
        sessionElapsedSeconds = tick.sessionElapsedSeconds,
        bufferedSeconds = tick.bufferedSeconds,
        bufferMemoryBytes = tick.bufferMemoryBytes,
        bufferMemoryFormatted = tick.bufferMemoryFormatted
    )

    /**
     * Projection of telemetry fields that can actually change what the UI renders.
     * Used to ignore 1 Hz steady-state ticks once the buffer is full so Deck Mode
     * and Home don't recompose when nothing visible changed.
     */
    internal fun telemetryDisplayKey(): TelemetryDisplayKey {
        val quickCap = bufferDurationSeconds.coerceAtLeast(1)
        val extendedCap = longBufferDurationSeconds.coerceAtLeast(1)
        val recordingCap = if (longBufferEnabled) maxOf(quickCap, extendedCap) else quickCap
        val displayedRecordingSeconds = when {
            isSessionRecording -> sessionElapsedSeconds.toInt().coerceAtLeast(0)
            isRecording -> minOf(recordingElapsedSeconds, recordingCap.toDouble()).toInt().coerceAtLeast(0)
            else -> 0
        }
        val displayedBufferedSeconds = minOf(bufferedSeconds, quickCap.toDouble()).toInt().coerceAtLeast(0)
        val displayedExtendedSeconds = if (longBufferEnabled) {
            minOf(extendedBufferElapsedSeconds, extendedCap.toDouble()).toInt().coerceAtLeast(0)
        } else {
            0
        }
        return TelemetryDisplayKey(
            displayedRecordingSeconds = displayedRecordingSeconds,
            displayedBufferedSeconds = displayedBufferedSeconds,
            isQuickBufferReady = bufferedSeconds >= quickCap,
            hasMinimumQuickBuffer = bufferedSeconds >= 1.0,
            displayedExtendedSeconds = displayedExtendedSeconds,
            isExtendedBufferReady = longBufferEnabled && extendedBufferElapsedSeconds >= extendedCap,
            bufferMemoryFormatted = bufferMemoryFormatted
        )
    }

    /** True when applying [tick] would alter anything visible in the companion UI. */
    fun hasVisibleTelemetryChange(tick: CompanionTelemetryTick): Boolean =
        telemetryDisplayKey() != applying(tick).telemetryDisplayKey()
}

internal data class TelemetryDisplayKey(
    val displayedRecordingSeconds: Int,
    val displayedBufferedSeconds: Int,
    val isQuickBufferReady: Boolean,
    val hasMinimumQuickBuffer: Boolean,
    val displayedExtendedSeconds: Int,
    val isExtendedBufferReady: Boolean,
    val bufferMemoryFormatted: String
)

@Serializable
data class CompanionTelemetryTick(
    val type: String = "telemetry_tick",
    val recordingElapsedSeconds: Double = 0.0,
    val extendedBufferElapsedSeconds: Double = 0.0,
    val sessionElapsedSeconds: Double = 0.0,
    val bufferedSeconds: Double = 0.0,
    val bufferMemoryBytes: Long = 0,
    val bufferMemoryFormatted: String = "0 MB"
)

@Serializable
data class CompanionThumbnailResponse(
    val type: String = "thumbnail_response",
    val clipId: String,
    val thumbnailBase64: String? = null
)

@Serializable
data class CompanionAudioLevelsMessage(
    val type: String = "audio_levels",
    val microphone: Double = 0.0,
    val systemAudio: Double = 0.0
)

@Serializable
data class CompanionActionFeedbackMessage(
    val type: String = "action_feedback",
    val kind: String = "info",
    val title: String = "",
    val message: String = ""
)

@Serializable
data class CompanionClipMediaResponse(
    val type: String = "clip_media_response",
    val clipId: String,
    val httpPort: Int = 0,
    val token: String? = null,
    val filename: String? = null,
    val fileSize: Long? = null,
    val mimeType: String? = null,
    val error: String? = null
)

@Serializable
data class CompanionPongMessage(
    val type: String = "pong"
)

@Serializable
data class CompanionErrorMessage(
    val type: String = "error",
    val message: String,
    /** Set when the Mac is turning this connection away; see [CompanionErrorCodes]. */
    val code: String? = null
)

object CompanionErrorCodes {
    /** The only code after which the Mac keeps the socket open. */
    const val NOT_AUTHORIZED = "not_authorized"
}
