import Foundation

// MARK: - Client Messages (iOS Companion -> macOS Server)

public struct CompanionClientMessage: Codable, Sendable, Equatable {
    public let type: String
    public let deviceId: String?
    public let deviceName: String?
    public let clientVersion: String?
    public let action: String?
    public let clipId: String?
    public let protocolVersion: Int?
    /// Base64 HMAC answering an `auth_challenge`; nil when this phone holds no secret for the Mac.
    public let proof: String?
    public let bundleId: String?
    public let target: String?
    public let volume: Double?
    public let displayId: String?
    public let profileId: String?
    public let durationSeconds: Int?
    public let isFavorite: Bool?
    public let tags: [String]?
    public let note: String?
    public let newName: String?
    public let position: String?
    public let size: String?
    public let active: Bool?

    public init(
        type: String,
        deviceId: String? = nil,
        deviceName: String? = nil,
        clientVersion: String? = nil,
        action: String? = nil,
        clipId: String? = nil,
        protocolVersion: Int? = nil,
        proof: String? = nil,
        bundleId: String? = nil,
        target: String? = nil,
        volume: Double? = nil,
        displayId: String? = nil,
        profileId: String? = nil,
        durationSeconds: Int? = nil,
        isFavorite: Bool? = nil,
        tags: [String]? = nil,
        note: String? = nil,
        newName: String? = nil,
        position: String? = nil,
        size: String? = nil,
        active: Bool? = nil
    ) {
        self.type = type
        self.deviceId = deviceId
        self.deviceName = deviceName
        self.clientVersion = clientVersion
        self.action = action
        self.clipId = clipId
        self.protocolVersion = protocolVersion
        self.proof = proof
        self.bundleId = bundleId
        self.target = target
        self.volume = volume
        self.displayId = displayId
        self.profileId = profileId
        self.durationSeconds = durationSeconds
        self.isFavorite = isFavorite
        self.tags = tags
        self.note = note
        self.newName = newName
        self.position = position
        self.size = size
        self.active = active
    }

    public static func hello(deviceId: String, deviceName: String, clientVersion: String = CompanionProtocol.clientVersion) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "hello",
            deviceId: deviceId,
            deviceName: deviceName,
            clientVersion: clientVersion,
            protocolVersion: CompanionProtocol.version
        )
    }

    public static func authProof(_ proof: String?) -> CompanionClientMessage {
        CompanionClientMessage(type: "auth_proof", proof: proof)
    }

    public static func action(_ actionName: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "action",
            action: actionName
        )
    }

    public static func getThumbnail(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "get_thumbnail",
            action: "get_thumbnail",
            clipId: clipId
        )
    }

    public static func revealClip(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "reveal_clip",
            action: "reveal_clip",
            clipId: clipId
        )
    }

    public static func deleteClip(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "delete_clip",
            action: "delete_clip",
            clipId: clipId
        )
    }

    public static func trimClip(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "trim_clip",
            action: "trim_clip",
            clipId: clipId
        )
    }

    public static func copyClip(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "copy_clip",
            action: "copy_clip",
            clipId: clipId
        )
    }

    public static func setVolume(target: String, volume: Double, maxGain: Double? = nil) -> CompanionClientMessage {
        let upperBound: Double
        if target == "microphone" {
            upperBound = max(1.0, min(4.0, maxGain ?? 4.0))
        } else {
            upperBound = 1.0
        }
        return CompanionClientMessage(
            type: "set_volume",
            action: "set_volume",
            target: target,
            volume: min(max(volume, 0.0), upperBound)
        )
    }

    public static func toggleAppMute(_ bundleId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "toggle_app_mute",
            action: "toggle_app_mute",
            bundleId: bundleId
        )
    }

    public static func unmuteAllApps() -> CompanionClientMessage {
        CompanionClientMessage(
            type: "unmute_all_apps",
            action: "unmute_all_apps"
        )
    }

    public static func selectDisplay(_ displayId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "select_display",
            action: "select_display",
            displayId: displayId
        )
    }

    public static func applyProfile(_ profileId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "apply_profile",
            action: "apply_profile",
            profileId: profileId
        )
    }

    public static func saveReplayDuration(_ durationSeconds: Int) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "save_replay_duration",
            action: "save_replay_duration",
            durationSeconds: max(1, durationSeconds)
        )
    }

    public static func subscribeAudioLevels() -> CompanionClientMessage {
        CompanionClientMessage(type: "subscribe_audio_levels")
    }

    public static func unsubscribeAudioLevels() -> CompanionClientMessage {
        CompanionClientMessage(type: "unsubscribe_audio_levels")
    }

    public static func toggleClipFavorite(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "toggle_clip_favorite",
            action: "toggle_clip_favorite",
            clipId: clipId
        )
    }

    public static func updateClipMetadata(
        clipId: String,
        isFavorite: Bool? = nil,
        tags: [String]? = nil,
        note: String? = nil
    ) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "update_clip_metadata",
            action: "update_clip_metadata",
            clipId: clipId,
            isFavorite: isFavorite,
            tags: tags,
            note: note
        )
    }

    public static func renameClip(clipId: String, newName: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "rename_clip",
            action: "rename_clip",
            clipId: clipId,
            newName: newName
        )
    }

    public static func setCameraLayout(position: String? = nil, size: String? = nil) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "set_camera_layout",
            action: "set_camera_layout",
            position: position,
            size: size
        )
    }

    public static func pushToMute(active: Bool) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "push_to_mute",
            action: "push_to_mute",
            active: active
        )
    }

    public static func requestClipMedia(_ clipId: String) -> CompanionClientMessage {
        CompanionClientMessage(
            type: "request_clip_media",
            action: "request_clip_media",
            clipId: clipId
        )
    }

    public static func ping() -> CompanionClientMessage {
        CompanionClientMessage(type: "ping")
    }
}

// MARK: - Protocol

public enum CompanionProtocol {
    /// ReplayCap refuses phones that send an older version in `hello`.
    public static let version = 2

    public static var clientVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
}

// MARK: - Action Names

public enum CompanionActions {
    public static let saveReplay = "saveReplay"
    public static let saveExtendedReplay = "saveExtendedReplay"
    public static let toggleBuffer = "toggleBuffer"
    public static let toggleSession = "toggleSession"
    public static let toggleMicrophone = "toggleMicrophone"
    public static let toggleSystemAudio = "toggleSystemAudio"
    public static let toggleCamera = "toggleCamera"
    public static let toggleCursor = "toggleCursor"
    public static let toggleAutoRecordGames = "toggleAutoRecordGames"
    public static let takeScreenshot = "takeScreenshot"
}

// MARK: - Server Response Models

public struct CompanionAuthResponse: Codable, Sendable, Equatable {
    public let type: String
    public let status: String // "approved", "pending", "denied"
    public let serverName: String
    public let serverVersion: String
    public let serverId: String?
    public let deviceName: String?
    /// With "pending": the code ReplayCap's Allow prompt shows.
    public let pairingCode: String?
    /// With "approved", only right after the user clicks Allow: the secret to keep for this Mac.
    public let pairingSecret: String?
    /// With "denied": "user_denied", "revoked" or "invalid_proof".
    public let reason: String?

    public init(
        type: String = "auth_response",
        status: String,
        serverName: String = "ReplayCap",
        serverVersion: String = "1.0",
        serverId: String? = nil,
        deviceName: String? = nil,
        pairingCode: String? = nil,
        pairingSecret: String? = nil,
        reason: String? = nil
    ) {
        self.type = type
        self.status = status
        self.serverName = serverName
        self.serverVersion = serverVersion
        self.serverId = serverId
        self.deviceName = deviceName
        self.pairingCode = pairingCode
        self.pairingSecret = pairingSecret
        self.reason = reason
    }

    private enum CodingKeys: String, CodingKey {
        case type, status, serverName, serverVersion, serverId, deviceName, pairingCode, pairingSecret, reason
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "auth_response"
        self.status = try container.decode(String.self, forKey: .status)
        self.serverName = try container.decodeIfPresent(String.self, forKey: .serverName) ?? "ReplayCap"
        self.serverVersion = try container.decodeIfPresent(String.self, forKey: .serverVersion) ?? "1.0"
        self.serverId = try container.decodeIfPresent(String.self, forKey: .serverId)
        self.deviceName = try container.decodeIfPresent(String.self, forKey: .deviceName)
        self.pairingCode = try container.decodeIfPresent(String.self, forKey: .pairingCode)
        self.pairingSecret = try container.decodeIfPresent(String.self, forKey: .pairingSecret)
        self.reason = try container.decodeIfPresent(String.self, forKey: .reason)
    }
}

/// Sent by a Mac this phone is paired with; answered with `auth_proof`.
public struct CompanionAuthChallenge: Codable, Sendable, Equatable {
    public let type: String
    public let nonce: String
    public let serverId: String
    public let serverName: String
    public let serverVersion: String

    public init(type: String = "auth_challenge", nonce: String, serverId: String, serverName: String = "ReplayCap", serverVersion: String = "1.0") {
        self.type = type
        self.nonce = nonce
        self.serverId = serverId
        self.serverName = serverName
        self.serverVersion = serverVersion
    }
}

public struct CompanionClipSummary: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let filename: String
    public let kind: String
    public let savedAt: Double
    public let duration: Double?
    public let fileSize: Int64?
    public let hasThumbnail: Bool
    public let isFavorite: Bool
    public let tags: [String]
    public let note: String

    public var isScreenshot: Bool {
        kind.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "screenshot"
    }

    public init(
        id: String,
        filename: String,
        kind: String = "replay",
        savedAt: Double = 0.0,
        duration: Double? = nil,
        fileSize: Int64? = nil,
        hasThumbnail: Bool = false,
        isFavorite: Bool = false,
        tags: [String] = [],
        note: String = ""
    ) {
        self.id = id
        self.filename = filename
        self.kind = kind
        self.savedAt = savedAt
        self.duration = duration
        self.fileSize = fileSize
        self.hasThumbnail = hasThumbnail
        self.isFavorite = isFavorite
        self.tags = tags
        self.note = note
    }

    private enum CodingKeys: String, CodingKey {
        case id, filename, kind, savedAt, duration, fileSize, hasThumbnail
        case isFavorite, tags, note
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.filename = try container.decode(String.self, forKey: .filename)
        self.kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? "replay"
        self.savedAt = try container.decodeIfPresent(Double.self, forKey: .savedAt) ?? 0.0
        self.duration = try container.decodeIfPresent(Double.self, forKey: .duration)
        self.fileSize = try container.decodeIfPresent(Int64.self, forKey: .fileSize)
        self.hasThumbnail = try container.decodeIfPresent(Bool.self, forKey: .hasThumbnail) ?? false
        self.isFavorite = try container.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.note = try container.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}

public struct CompanionAudioApp: Codable, Sendable, Identifiable, Equatable {
    public let bundleId: String
    public let name: String
    public let isMuted: Bool
    public let isRunning: Bool
    public let iconBase64: String?

    public var id: String { bundleId }

    public init(
        bundleId: String,
        name: String,
        isMuted: Bool = false,
        isRunning: Bool = true,
        iconBase64: String? = nil
    ) {
        self.bundleId = bundleId
        self.name = name
        self.isMuted = isMuted
        self.isRunning = isRunning
        self.iconBase64 = iconBase64
    }

    private enum CodingKeys: String, CodingKey {
        case bundleId, name, isMuted, isRunning, iconBase64
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.bundleId = try container.decode(String.self, forKey: .bundleId)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? self.bundleId
        self.isMuted = try container.decodeIfPresent(Bool.self, forKey: .isMuted) ?? false
        self.isRunning = try container.decodeIfPresent(Bool.self, forKey: .isRunning) ?? true
        self.iconBase64 = try container.decodeIfPresent(String.self, forKey: .iconBase64)
    }
}

public struct CompanionDisplayInfo: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let isActive: Bool
    public let isConnected: Bool

    public init(
        id: String,
        name: String,
        isActive: Bool = false,
        isConnected: Bool = true
    ) {
        self.id = id
        self.name = name
        self.isActive = isActive
        self.isConnected = isConnected
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, isActive, isConnected
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? self.id
        self.isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive) ?? false
        self.isConnected = try container.decodeIfPresent(Bool.self, forKey: .isConnected) ?? true
    }
}

public struct CompanionProfileSummary: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let summary: String
    public let isActive: Bool

    public init(
        id: String,
        name: String,
        summary: String = "",
        isActive: Bool = false
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.isActive = isActive
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, summary, isActive
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? "Profile"
        self.summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? ""
        self.isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive) ?? false
    }
}

public struct CompanionStateSnapshot: Codable, Sendable, Equatable {
    public let type: String
    public let isRecording: Bool
    public let isSessionRecording: Bool
    public let saveStatus: String
    public let recordingElapsedSeconds: Double
    public let extendedBufferElapsedSeconds: Double
    public let sessionElapsedSeconds: Double
    public let bufferedSeconds: Double
    public let bufferDurationSeconds: Int
    public let bufferMemoryBytes: Int64
    public let bufferMemoryFormatted: String
    public let longBufferEnabled: Bool
    public let longBufferDurationSeconds: Int
    public let capturedDisplayName: String?
    public let isUsingFallbackDisplay: Bool
    public let isMicrophoneEnabled: Bool
    public let isMicrophoneMuted: Bool
    public let isSystemAudioEnabled: Bool
    public let isSystemAudioMuted: Bool
    public let microphoneVolume: Double
    public let microphoneGain: Double
    public let microphoneGainMax: Double
    public let systemAudioVolume: Double
    public let perAppAudioEnabled: Bool
    /// Whether the Mac is adding the camera to recordings. Absent from Macs
    /// that predate the camera overlay; decodes as off.
    public let isCameraOverlayEnabled: Bool
    /// Whether Camera Overlay is switched on in the Mac's Customise Features.
    /// The Mac ignores the camera toggle otherwise, so the camera control is
    /// only shown when this is true. Absent from older Macs; decodes as false.
    public let isCameraOverlayAvailable: Bool
    /// Whether this ReplayCap build supports remote screenshot capture.
    /// Absent from older Macs; decodes as false.
    public let isScreenshotAvailable: Bool
    public let isExtendedReplayAvailable: Bool
    public let isSessionRecordingAvailable: Bool
    public let isAudioMixingAvailable: Bool
    public let isQuickSavePresetsAvailable: Bool
    public let isCaptureProfilesAvailable: Bool
    public let isAutoRecordGamesAvailable: Bool
    public let autoRecordGamesEnabled: Bool
    public let activeGameName: String?
    public let showCursorInRecordings: Bool
    public let cameraOverlayPosition: String?
    public let cameraOverlaySize: String?
    public let warnings: [String]
    public let audioApps: [CompanionAudioApp]
    public let displays: [CompanionDisplayInfo]
    public let profiles: [CompanionProfileSummary]
    public let recentClips: [CompanionClipSummary]
    /// The Mac's Appearance settings; nil from ReplayCap builds without theming.
    public let theme: CompanionTheme?

    public init(
        type: String = "state_snapshot",
        isRecording: Bool = false,
        isSessionRecording: Bool = false,
        saveStatus: String = "idle",
        recordingElapsedSeconds: Double = 0.0,
        extendedBufferElapsedSeconds: Double = 0.0,
        sessionElapsedSeconds: Double = 0.0,
        bufferedSeconds: Double = 0.0,
        bufferDurationSeconds: Int = 30,
        bufferMemoryBytes: Int64 = 0,
        bufferMemoryFormatted: String = "0 MB",
        longBufferEnabled: Bool = false,
        longBufferDurationSeconds: Int = 300,
        capturedDisplayName: String? = nil,
        isUsingFallbackDisplay: Bool = false,
        isMicrophoneEnabled: Bool = false,
        isMicrophoneMuted: Bool = false,
        isSystemAudioEnabled: Bool = true,
        isSystemAudioMuted: Bool = false,
        microphoneVolume: Double = 1.0,
        microphoneGain: Double? = nil,
        microphoneGainMax: Double = 1.0,
        systemAudioVolume: Double = 1.0,
        perAppAudioEnabled: Bool = false,
        isCameraOverlayEnabled: Bool = false,
        isCameraOverlayAvailable: Bool = false,
        isScreenshotAvailable: Bool = false,
        isExtendedReplayAvailable: Bool = true,
        isSessionRecordingAvailable: Bool = true,
        isAudioMixingAvailable: Bool = true,
        isQuickSavePresetsAvailable: Bool = true,
        isCaptureProfilesAvailable: Bool = true,
        isAutoRecordGamesAvailable: Bool = false,
        autoRecordGamesEnabled: Bool = false,
        activeGameName: String? = nil,
        showCursorInRecordings: Bool = true,
        cameraOverlayPosition: String? = nil,
        cameraOverlaySize: String? = nil,
        warnings: [String] = [],
        audioApps: [CompanionAudioApp] = [],
        displays: [CompanionDisplayInfo] = [],
        profiles: [CompanionProfileSummary] = [],
        recentClips: [CompanionClipSummary] = [],
        theme: CompanionTheme? = nil
    ) {
        self.type = type
        self.isRecording = isRecording
        self.isSessionRecording = isSessionRecording
        self.saveStatus = saveStatus
        self.recordingElapsedSeconds = recordingElapsedSeconds
        self.extendedBufferElapsedSeconds = extendedBufferElapsedSeconds
        self.sessionElapsedSeconds = sessionElapsedSeconds
        self.bufferedSeconds = bufferedSeconds
        self.bufferDurationSeconds = bufferDurationSeconds
        self.bufferMemoryBytes = bufferMemoryBytes
        self.bufferMemoryFormatted = bufferMemoryFormatted
        self.longBufferEnabled = longBufferEnabled
        self.longBufferDurationSeconds = longBufferDurationSeconds
        self.capturedDisplayName = capturedDisplayName
        self.isUsingFallbackDisplay = isUsingFallbackDisplay
        self.isMicrophoneEnabled = isMicrophoneEnabled
        self.isMicrophoneMuted = isMicrophoneMuted
        self.isSystemAudioEnabled = isSystemAudioEnabled
        self.isSystemAudioMuted = isSystemAudioMuted
        self.microphoneVolume = microphoneVolume
        self.microphoneGain = microphoneGain ?? microphoneVolume
        self.microphoneGainMax = max(1.0, microphoneGainMax)
        self.systemAudioVolume = systemAudioVolume
        self.perAppAudioEnabled = perAppAudioEnabled
        self.isCameraOverlayEnabled = isCameraOverlayEnabled
        self.isCameraOverlayAvailable = isCameraOverlayAvailable
        self.isScreenshotAvailable = isScreenshotAvailable
        self.isExtendedReplayAvailable = isExtendedReplayAvailable
        self.isSessionRecordingAvailable = isSessionRecordingAvailable
        self.isAudioMixingAvailable = isAudioMixingAvailable
        self.isQuickSavePresetsAvailable = isQuickSavePresetsAvailable
        self.isCaptureProfilesAvailable = isCaptureProfilesAvailable
        self.isAutoRecordGamesAvailable = isAutoRecordGamesAvailable
        self.autoRecordGamesEnabled = autoRecordGamesEnabled
        self.activeGameName = activeGameName
        self.showCursorInRecordings = showCursorInRecordings
        self.cameraOverlayPosition = cameraOverlayPosition
        self.cameraOverlaySize = cameraOverlaySize
        self.warnings = warnings
        self.audioApps = audioApps
        self.displays = displays
        self.profiles = profiles
        self.recentClips = recentClips
        self.theme = theme
    }

    public static var empty: CompanionStateSnapshot {
        CompanionStateSnapshot()
    }

    public var isSaveInProgress: Bool {
        saveStatus.caseInsensitiveCompare("saving") == .orderedSame ||
        saveStatus.caseInsensitiveCompare("busy") == .orderedSame
    }

    public var isSaveSuccess: Bool {
        saveStatus.caseInsensitiveCompare("saved") == .orderedSame
    }

    public var isSaveFailed: Bool {
        saveStatus.caseInsensitiveCompare("failed") == .orderedSame
    }

    public var canSaveQuickReplay: Bool {
        isRecording && bufferedSeconds >= 1.0 && !isSaveInProgress
    }

    public var canSaveExtendedReplay: Bool {
        isRecording && longBufferEnabled && !isSaveInProgress
    }

    public var mutedAudioAppsCount: Int {
        guard isSystemAudioEnabled && !perAppAudioEnabled else { return 0 }
        return audioApps.filter(\.isMuted).count
    }

    public var activeDisplayName: String? {
        displays.first(where: \.isActive)?.name ?? capturedDisplayName
    }

    public var activeProfileName: String? {
        profiles.first(where: \.isActive)?.name
    }

    public var hasCaptureSetupOptions: Bool {
        !displays.isEmpty ||
        (isCaptureProfilesAvailable && !profiles.isEmpty) ||
        isAutoRecordGamesAvailable ||
        isCameraOverlayAvailable
    }

    public struct TelemetryDisplayKey: Equatable, Sendable {
        public let displayedRecordingSeconds: Int
        public let displayedBufferedSeconds: Int
        public let isQuickBufferReady: Bool
        public let hasMinimumQuickBuffer: Bool
        public let displayedExtendedSeconds: Int
        public let isExtendedBufferReady: Bool
        public let bufferMemoryFormatted: String
    }

    /// Captures the UI-visible projection of live telemetry fields so redundant 1 Hz ticks
    /// can be skipped once displayed counters, readiness flags, and memory formatting stabilize.
    public func telemetryDisplayKey() -> TelemetryDisplayKey {
        let quickCap = max(1, bufferDurationSeconds)
        let extendedCap = max(1, longBufferDurationSeconds)
        let recordingCap = longBufferEnabled ? max(quickCap, extendedCap) : quickCap

        let displayedRecordingSeconds: Int
        if isSessionRecording {
            displayedRecordingSeconds = max(0, Int(sessionElapsedSeconds))
        } else if isRecording {
            displayedRecordingSeconds = max(0, Int(min(recordingElapsedSeconds, Double(recordingCap))))
        } else {
            displayedRecordingSeconds = 0
        }

        let displayedBufferedSeconds = max(0, Int(min(bufferedSeconds, Double(quickCap))))
        let isQuickBufferReady = bufferedSeconds >= Double(quickCap)
        let hasMinimumQuickBuffer = bufferedSeconds >= 1.0
        let displayedExtendedSeconds = longBufferEnabled
            ? max(0, Int(min(extendedBufferElapsedSeconds, Double(extendedCap))))
            : 0
        let isExtendedBufferReady = longBufferEnabled && extendedBufferElapsedSeconds >= Double(extendedCap)

        return TelemetryDisplayKey(
            displayedRecordingSeconds: displayedRecordingSeconds,
            displayedBufferedSeconds: displayedBufferedSeconds,
            isQuickBufferReady: isQuickBufferReady,
            hasMinimumQuickBuffer: hasMinimumQuickBuffer,
            displayedExtendedSeconds: displayedExtendedSeconds,
            isExtendedBufferReady: isExtendedBufferReady,
            bufferMemoryFormatted: bufferMemoryFormatted
        )
    }

    /// Returns true if applying `tick` changes any telemetry value visible in the UI.
    public func hasVisibleTelemetryChange(_ tick: CompanionTelemetryTick) -> Bool {
        telemetryDisplayKey() != applying(tick).telemetryDisplayKey()
    }

    /// Returns a copy of this snapshot with live telemetry fields updated while preserving all other fields.
    public func applying(_ tick: CompanionTelemetryTick) -> CompanionStateSnapshot {
        CompanionStateSnapshot(
            type: type,
            isRecording: isRecording,
            isSessionRecording: isSessionRecording,
            saveStatus: saveStatus,
            recordingElapsedSeconds: tick.recordingElapsedSeconds,
            extendedBufferElapsedSeconds: tick.extendedBufferElapsedSeconds,
            sessionElapsedSeconds: tick.sessionElapsedSeconds,
            bufferedSeconds: tick.bufferedSeconds,
            bufferDurationSeconds: bufferDurationSeconds,
            bufferMemoryBytes: tick.bufferMemoryBytes,
            bufferMemoryFormatted: tick.bufferMemoryFormatted,
            longBufferEnabled: longBufferEnabled,
            longBufferDurationSeconds: longBufferDurationSeconds,
            capturedDisplayName: capturedDisplayName,
            isUsingFallbackDisplay: isUsingFallbackDisplay,
            isMicrophoneEnabled: isMicrophoneEnabled,
            isMicrophoneMuted: isMicrophoneMuted,
            isSystemAudioEnabled: isSystemAudioEnabled,
            isSystemAudioMuted: isSystemAudioMuted,
            microphoneVolume: microphoneVolume,
            microphoneGain: microphoneGain,
            microphoneGainMax: microphoneGainMax,
            systemAudioVolume: systemAudioVolume,
            perAppAudioEnabled: perAppAudioEnabled,
            isCameraOverlayEnabled: isCameraOverlayEnabled,
            isCameraOverlayAvailable: isCameraOverlayAvailable,
            isScreenshotAvailable: isScreenshotAvailable,
            isExtendedReplayAvailable: isExtendedReplayAvailable,
            isSessionRecordingAvailable: isSessionRecordingAvailable,
            isAudioMixingAvailable: isAudioMixingAvailable,
            isQuickSavePresetsAvailable: isQuickSavePresetsAvailable,
            isCaptureProfilesAvailable: isCaptureProfilesAvailable,
            isAutoRecordGamesAvailable: isAutoRecordGamesAvailable,
            autoRecordGamesEnabled: autoRecordGamesEnabled,
            activeGameName: activeGameName,
            showCursorInRecordings: showCursorInRecordings,
            cameraOverlayPosition: cameraOverlayPosition,
            cameraOverlaySize: cameraOverlaySize,
            warnings: warnings,
            audioApps: audioApps,
            displays: displays,
            profiles: profiles,
            recentClips: recentClips,
            theme: theme
        )
    }

    private enum CodingKeys: String, CodingKey {
        case type, isRecording, isSessionRecording, saveStatus
        case recordingElapsedSeconds, extendedBufferElapsedSeconds, sessionElapsedSeconds
        case bufferedSeconds, bufferDurationSeconds, bufferMemoryBytes, bufferMemoryFormatted
        case longBufferEnabled, longBufferDurationSeconds, capturedDisplayName, isUsingFallbackDisplay
        case isMicrophoneEnabled, isMicrophoneMuted, isSystemAudioEnabled, isSystemAudioMuted
        case microphoneVolume, microphoneGain, microphoneGainMax, systemAudioVolume, perAppAudioEnabled
        case isCameraOverlayEnabled, isCameraOverlayAvailable, isScreenshotAvailable
        case isExtendedReplayAvailable, isSessionRecordingAvailable, isAudioMixingAvailable
        case isQuickSavePresetsAvailable, isCaptureProfilesAvailable
        case isAutoRecordGamesAvailable, autoRecordGamesEnabled, activeGameName
        case showCursorInRecordings, cameraOverlayPosition, cameraOverlaySize, warnings
        case audioApps, displays, profiles, recentClips, theme
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "state_snapshot"
        self.isRecording = try container.decodeIfPresent(Bool.self, forKey: .isRecording) ?? false
        self.isSessionRecording = try container.decodeIfPresent(Bool.self, forKey: .isSessionRecording) ?? false
        self.saveStatus = try container.decodeIfPresent(String.self, forKey: .saveStatus) ?? "idle"
        self.recordingElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .recordingElapsedSeconds) ?? 0.0
        self.extendedBufferElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .extendedBufferElapsedSeconds) ?? 0.0
        self.sessionElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .sessionElapsedSeconds) ?? 0.0
        self.bufferedSeconds = try container.decodeIfPresent(Double.self, forKey: .bufferedSeconds) ?? 0.0
        self.bufferDurationSeconds = try container.decodeIfPresent(Int.self, forKey: .bufferDurationSeconds) ?? 30
        self.bufferMemoryBytes = try container.decodeIfPresent(Int64.self, forKey: .bufferMemoryBytes) ?? 0
        self.bufferMemoryFormatted = try container.decodeIfPresent(String.self, forKey: .bufferMemoryFormatted) ?? "0 MB"
        self.longBufferEnabled = try container.decodeIfPresent(Bool.self, forKey: .longBufferEnabled) ?? false
        self.longBufferDurationSeconds = try container.decodeIfPresent(Int.self, forKey: .longBufferDurationSeconds) ?? 300
        self.capturedDisplayName = try container.decodeIfPresent(String.self, forKey: .capturedDisplayName)
        self.isUsingFallbackDisplay = try container.decodeIfPresent(Bool.self, forKey: .isUsingFallbackDisplay) ?? false
        self.isMicrophoneEnabled = try container.decodeIfPresent(Bool.self, forKey: .isMicrophoneEnabled) ?? false
        self.isMicrophoneMuted = try container.decodeIfPresent(Bool.self, forKey: .isMicrophoneMuted) ?? false
        self.isSystemAudioEnabled = try container.decodeIfPresent(Bool.self, forKey: .isSystemAudioEnabled) ?? true
        self.isSystemAudioMuted = try container.decodeIfPresent(Bool.self, forKey: .isSystemAudioMuted) ?? false
        let decodedMicVolume = try container.decodeIfPresent(Double.self, forKey: .microphoneVolume) ?? 1.0
        self.microphoneVolume = decodedMicVolume
        self.microphoneGain = try container.decodeIfPresent(Double.self, forKey: .microphoneGain) ?? decodedMicVolume
        self.microphoneGainMax = max(1.0, try container.decodeIfPresent(Double.self, forKey: .microphoneGainMax) ?? 1.0)
        self.systemAudioVolume = try container.decodeIfPresent(Double.self, forKey: .systemAudioVolume) ?? 1.0
        self.perAppAudioEnabled = try container.decodeIfPresent(Bool.self, forKey: .perAppAudioEnabled) ?? false
        self.isCameraOverlayEnabled = try container.decodeIfPresent(Bool.self, forKey: .isCameraOverlayEnabled) ?? false
        self.isCameraOverlayAvailable = try container.decodeIfPresent(Bool.self, forKey: .isCameraOverlayAvailable) ?? false
        self.isScreenshotAvailable = try container.decodeIfPresent(Bool.self, forKey: .isScreenshotAvailable) ?? false
        self.isExtendedReplayAvailable = try container.decodeIfPresent(Bool.self, forKey: .isExtendedReplayAvailable) ?? true
        self.isSessionRecordingAvailable = try container.decodeIfPresent(Bool.self, forKey: .isSessionRecordingAvailable) ?? true
        self.isAudioMixingAvailable = try container.decodeIfPresent(Bool.self, forKey: .isAudioMixingAvailable) ?? true
        self.isQuickSavePresetsAvailable = try container.decodeIfPresent(Bool.self, forKey: .isQuickSavePresetsAvailable) ?? true
        self.isCaptureProfilesAvailable = try container.decodeIfPresent(Bool.self, forKey: .isCaptureProfilesAvailable) ?? true
        self.isAutoRecordGamesAvailable = try container.decodeIfPresent(Bool.self, forKey: .isAutoRecordGamesAvailable) ?? false
        self.autoRecordGamesEnabled = try container.decodeIfPresent(Bool.self, forKey: .autoRecordGamesEnabled) ?? false
        self.activeGameName = try container.decodeIfPresent(String.self, forKey: .activeGameName)
        self.showCursorInRecordings = try container.decodeIfPresent(Bool.self, forKey: .showCursorInRecordings) ?? true
        self.cameraOverlayPosition = try container.decodeIfPresent(String.self, forKey: .cameraOverlayPosition)
        self.cameraOverlaySize = try container.decodeIfPresent(String.self, forKey: .cameraOverlaySize)
        self.warnings = try container.decodeIfPresent([String].self, forKey: .warnings) ?? []
        self.audioApps = try container.decodeIfPresent([CompanionAudioApp].self, forKey: .audioApps) ?? []
        self.displays = try container.decodeIfPresent([CompanionDisplayInfo].self, forKey: .displays) ?? []
        self.profiles = try container.decodeIfPresent([CompanionProfileSummary].self, forKey: .profiles) ?? []
        self.recentClips = try container.decodeIfPresent([CompanionClipSummary].self, forKey: .recentClips) ?? []
        // A malformed theme must not cost the rest of the snapshot.
        self.theme = try? container.decodeIfPresent(CompanionTheme.self, forKey: .theme)
    }
}

public struct CompanionTelemetryTick: Codable, Sendable, Equatable {
    public let type: String
    public let recordingElapsedSeconds: Double
    public let extendedBufferElapsedSeconds: Double
    public let sessionElapsedSeconds: Double
    public let bufferedSeconds: Double
    public let bufferMemoryBytes: Int64
    public let bufferMemoryFormatted: String

    public init(
        type: String = "telemetry_tick",
        recordingElapsedSeconds: Double = 0.0,
        extendedBufferElapsedSeconds: Double = 0.0,
        sessionElapsedSeconds: Double = 0.0,
        bufferedSeconds: Double = 0.0,
        bufferMemoryBytes: Int64 = 0,
        bufferMemoryFormatted: String = "0 MB"
    ) {
        self.type = type
        self.recordingElapsedSeconds = recordingElapsedSeconds
        self.extendedBufferElapsedSeconds = extendedBufferElapsedSeconds
        self.sessionElapsedSeconds = sessionElapsedSeconds
        self.bufferedSeconds = bufferedSeconds
        self.bufferMemoryBytes = bufferMemoryBytes
        self.bufferMemoryFormatted = bufferMemoryFormatted
    }

    private enum CodingKeys: String, CodingKey {
        case type, recordingElapsedSeconds, extendedBufferElapsedSeconds, sessionElapsedSeconds
        case bufferedSeconds, bufferMemoryBytes, bufferMemoryFormatted
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "telemetry_tick"
        self.recordingElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .recordingElapsedSeconds) ?? 0.0
        self.extendedBufferElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .extendedBufferElapsedSeconds) ?? 0.0
        self.sessionElapsedSeconds = try container.decodeIfPresent(Double.self, forKey: .sessionElapsedSeconds) ?? 0.0
        self.bufferedSeconds = try container.decodeIfPresent(Double.self, forKey: .bufferedSeconds) ?? 0.0
        self.bufferMemoryBytes = try container.decodeIfPresent(Int64.self, forKey: .bufferMemoryBytes) ?? 0
        self.bufferMemoryFormatted = try container.decodeIfPresent(String.self, forKey: .bufferMemoryFormatted) ?? "0 MB"
    }
}

public struct CompanionThumbnailResponse: Codable, Sendable, Equatable {
    public let type: String
    public let clipId: String
    public let thumbnailBase64: String?

    public init(
        type: String = "thumbnail_response",
        clipId: String,
        thumbnailBase64: String? = nil
    ) {
        self.type = type
        self.clipId = clipId
        self.thumbnailBase64 = thumbnailBase64
    }
}

public struct CompanionPongMessage: Codable, Sendable, Equatable {
    public let type: String

    public init(type: String = "pong") {
        self.type = type
    }
}

public struct CompanionErrorMessage: Codable, Sendable, Equatable {
    public let type: String
    public let message: String
    /// Every code except "not_authorized" means ReplayCap is about to close the connection.
    public let code: String?

    public init(type: String = "error", message: String, code: String? = nil) {
        self.type = type
        self.message = message
        self.code = code
    }

    /// Whether this error explains why the connection is about to close.
    public var endsConnection: Bool {
        guard let code = code else { return false }
        return code != "not_authorized"
    }
}

public struct CompanionAudioLevelsMessage: Codable, Sendable, Equatable {
    public let type: String
    public let microphone: Double
    public let systemAudio: Double

    public init(type: String = "audio_levels", microphone: Double = 0.0, systemAudio: Double = 0.0) {
        self.type = type
        self.microphone = microphone
        self.systemAudio = systemAudio
    }

    private enum CodingKeys: String, CodingKey {
        case type, microphone, systemAudio
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "audio_levels"
        self.microphone = try container.decodeIfPresent(Double.self, forKey: .microphone) ?? 0.0
        self.systemAudio = try container.decodeIfPresent(Double.self, forKey: .systemAudio) ?? 0.0
    }
}

public struct CompanionActionFeedbackMessage: Codable, Sendable, Equatable, Identifiable {
    public enum Kind: String, Sendable, Equatable {
        case error
        case info
        case success
    }

    public let id: UUID
    public let type: String
    public let kind: String
    public let title: String
    public let message: String

    public var parsedKind: Kind {
        Kind(rawValue: kind.lowercased()) ?? .info
    }

    public init(
        id: UUID = UUID(),
        type: String = "action_feedback",
        kind: String = "info",
        title: String,
        message: String
    ) {
        self.id = id
        self.type = type
        self.kind = kind
        self.title = title
        self.message = message
    }

    private enum CodingKeys: String, CodingKey {
        case type, kind, title, message
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = UUID()
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "action_feedback"
        self.kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? "info"
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.message = try container.decodeIfPresent(String.self, forKey: .message) ?? ""
    }

    public static func == (lhs: CompanionActionFeedbackMessage, rhs: CompanionActionFeedbackMessage) -> Bool {
        lhs.type == rhs.type && lhs.kind == rhs.kind && lhs.title == rhs.title && lhs.message == rhs.message
    }
}

public struct CompanionClipMediaResponse: Codable, Sendable, Equatable {
    public let type: String
    public let clipId: String
    public let httpPort: Int?
    public let token: String?
    public let filename: String?
    public let fileSize: Int64?
    public let mimeType: String?
    public let error: String?

    public init(
        type: String = "clip_media_response",
        clipId: String,
        httpPort: Int? = nil,
        token: String? = nil,
        filename: String? = nil,
        fileSize: Int64? = nil,
        mimeType: String? = nil,
        error: String? = nil
    ) {
        self.type = type
        self.clipId = clipId
        self.httpPort = httpPort
        self.token = token
        self.filename = filename
        self.fileSize = fileSize
        self.mimeType = mimeType
        self.error = error
    }

    private enum CodingKeys: String, CodingKey {
        case type, clipId, httpPort, token, filename, fileSize, mimeType, error
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.type = try container.decodeIfPresent(String.self, forKey: .type) ?? "clip_media_response"
        self.clipId = try container.decode(String.self, forKey: .clipId)
        self.httpPort = try container.decodeIfPresent(Int.self, forKey: .httpPort)
        self.token = try container.decodeIfPresent(String.self, forKey: .token)
        self.filename = try container.decodeIfPresent(String.self, forKey: .filename)
        self.fileSize = try container.decodeIfPresent(Int64.self, forKey: .fileSize)
        self.mimeType = try container.decodeIfPresent(String.self, forKey: .mimeType)
        self.error = try container.decodeIfPresent(String.self, forKey: .error)
    }

    /// Builds `http://<connectedHost>:<httpPort>/clips/<clipId>?token=<token>`, wrapping IPv6 hosts in brackets.
    public func mediaURL(connectedHost: String) -> URL? {
        guard error == nil,
              let port = httpPort, (1...65535).contains(port),
              let token = token, !token.isEmpty else {
            return nil
        }

        let cleanHost = connectedHost.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: "%").first ?? connectedHost
        guard !cleanHost.isEmpty else { return nil }

        let formattedHost: String
        if cleanHost.contains(":") && !cleanHost.hasPrefix("[") {
            formattedHost = "[\(cleanHost)]"
        } else {
            formattedHost = cleanHost
        }

        var components = URLComponents()
        components.path = "/clips/\(clipId)"
        components.queryItems = [URLQueryItem(name: "token", value: token)]
        guard let suffix = components.string else { return nil }
        return URL(string: "http://\(formattedHost):\(port)\(suffix)")
    }
}
