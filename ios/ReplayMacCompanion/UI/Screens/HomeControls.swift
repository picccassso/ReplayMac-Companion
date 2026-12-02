import Foundation

/// The actions on the Home grid, in the desktop Home page's order. Camera only
/// appears when the Mac has Camera Overlay switched on in Customise Features.
public enum HomeControl: Sendable, Equatable, CaseIterable {
    case saveReplay
    case takeScreenshot
    case saveExtendedReplay
    case replayBuffer
    case session
    case microphone
    case systemAudio
    case camera
}

public struct ControlTileSpec: Sendable, Equatable {
    public let control: HomeControl
    public let title: String
    public let subtitle: String
    public let tone: TileTone
    public let isEnabled: Bool
    public let isLoading: Bool
    public let compactTitle: String?
    public let hasSecondaryAction: Bool

    public init(
        control: HomeControl,
        title: String,
        subtitle: String,
        tone: TileTone,
        isEnabled: Bool,
        isLoading: Bool = false,
        compactTitle: String? = nil,
        hasSecondaryAction: Bool = false
    ) {
        self.control = control
        self.title = title
        self.subtitle = subtitle
        self.tone = tone
        self.isEnabled = isEnabled
        self.isLoading = isLoading
        self.compactTitle = compactTitle
        self.hasSecondaryAction = hasSecondaryAction
    }
}

/// Wording and state for the Home screen, kept in one place (like the desktop's
/// ReplayControlLabels) so the portrait and landscape layouts always agree.
public enum HomeControlLabels {

    public static func headline(_ snapshot: CompanionStateSnapshot) -> String {
        if snapshot.isSessionRecording {
            return "Session recording"
        } else if snapshot.isRecording {
            return "Replay buffer running"
        } else {
            return "Not recording"
        }
    }

    /// Recording time shown to the user, capped at the largest configured
    /// replay window — matching the desktop's MenuBarState.displayedRecordingSeconds.
    /// Session recording shows uncapped elapsed time instead.
    public static func displayedRecordingSeconds(_ snapshot: CompanionStateSnapshot) -> Double {
        if snapshot.isSessionRecording {
            return snapshot.sessionElapsedSeconds
        }
        let quickCap = Double(snapshot.bufferDurationSeconds)
        let cap = snapshot.longBufferEnabled
            ? max(quickCap, Double(snapshot.longBufferDurationSeconds))
            : quickCap
        return min(snapshot.recordingElapsedSeconds, cap)
    }

    public static func subheadline(_ snapshot: CompanionStateSnapshot) -> String {
        if !snapshot.isRecording && !snapshot.isSessionRecording {
            return "Start the replay buffer to keep your last \(snapshot.bufferDurationSeconds) seconds ready to save."
        }
        let elapsed = displayedRecordingSeconds(snapshot)
        let display: String?
        if let d = snapshot.capturedDisplayName {
            display = snapshot.isUsingFallbackDisplay ? "\(d) (Fallback)" : d
        } else {
            display = nil
        }
        let parts = [formatDurationSeconds(elapsed), display].compactMap { $0 }
        return parts.joined(separator: " · ")
    }

    /// "Save Last 5m" for whole minutes, otherwise "Save Last 90s".
    public static func extendedReplayTitle(_ seconds: Int) -> String {
        if seconds >= 60 && seconds % 60 == 0 {
            return "Save Last \(seconds / 60)m"
        } else {
            return "Save Last \(seconds)s"
        }
    }

    /// Compact title for whole minutes ("Save 5m") or seconds ("Save 90s").
    public static func extendedReplayCompactTitle(_ seconds: Int) -> String {
        if seconds >= 60 && seconds % 60 == 0 {
            return "Save \(seconds / 60)m"
        } else {
            return "Save \(seconds)s"
        }
    }

    public static func tiles(_ snapshot: CompanionStateSnapshot) -> [ControlTileSpec] {
        var tiles: [ControlTileSpec] = [saveReplay(snapshot)]
        if snapshot.isScreenshotAvailable {
            tiles.append(takeScreenshot())
        }
        if snapshot.isExtendedReplayAvailable {
            tiles.append(saveExtendedReplay(snapshot))
        }
        tiles.append(replayBuffer(snapshot))
        if snapshot.isSessionRecordingAvailable {
            tiles.append(session(snapshot))
        }
        tiles.append(
            audioSource(
                control: .microphone,
                title: "Microphone",
                isEnabled: snapshot.isMicrophoneEnabled,
                isMuted: snapshot.isMicrophoneMuted,
                hasSecondaryAction: snapshot.isAudioMixingAvailable
            )
        )
        tiles.append(systemAudioSource(snapshot))
        if snapshot.isCameraOverlayAvailable {
            tiles.append(camera(snapshot))
        }
        return tiles
    }

    public static func autoRecordStatusLabel(_ snapshot: CompanionStateSnapshot) -> String? {
        guard snapshot.autoRecordGamesEnabled else { return nil }
        if let game = snapshot.activeGameName?.trimmingCharacters(in: .whitespacesAndNewlines), !game.isEmpty {
            return "Auto-recording · \(game)"
        }
        return "Waiting for a game…"
    }

    public static func setupPillLabel(_ snapshot: CompanionStateSnapshot) -> String? {
        guard snapshot.hasCaptureSetupOptions else { return nil }
        let parts = [snapshot.activeDisplayName, snapshot.isCaptureProfilesAvailable ? snapshot.activeProfileName : nil]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.isEmpty ? "Display & Profiles" : parts.joined(separator: " · ")
    }

    public static func volumePercentageLabel(_ volume: Double, max maxGain: Double = 1.0) -> String {
        let upper = Swift.max(1.0, maxGain)
        let clamped = min(Swift.max(volume, 0.0), upper)
        return "\(Int((clamped * 100.0).rounded()))%"
    }

    public static func iconFor(_ control: HomeControl, snapshot: CompanionStateSnapshot) -> String {
        switch control {
        case .saveReplay:
            return "arrow.down.to.line.compact"
        case .takeScreenshot:
            return "camera.viewfinder"
        case .saveExtendedReplay:
            return "clock.arrow.circlepath"
        case .replayBuffer:
            return snapshot.isRecording ? "pause.fill" : "play.fill"
        case .session:
            return snapshot.isSessionRecording ? "stop.fill" : "record.circle"
        case .microphone:
            return (snapshot.isMicrophoneEnabled && !snapshot.isMicrophoneMuted) ? "mic.fill" : "mic.slash.fill"
        case .systemAudio:
            return (snapshot.isSystemAudioEnabled && !snapshot.isSystemAudioMuted) ? "speaker.wave.2.fill" : "speaker.slash.fill"
        case .camera:
            return snapshot.isCameraOverlayEnabled ? "video.fill" : "video.slash.fill"
        }
    }

    private static func saveReplay(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        let subtitle: String
        if snapshot.isSaveInProgress {
            subtitle = "Saving…"
        } else if snapshot.isSaveSuccess {
            subtitle = "Saved"
        } else if snapshot.isSaveFailed {
            subtitle = "Save failed"
        } else if !snapshot.isRecording {
            subtitle = "Buffer stopped"
        } else if snapshot.bufferedSeconds < 1.0 {
            subtitle = "Buffering…"
        } else {
            subtitle = "Ready"
        }

        return ControlTileSpec(
            control: .saveReplay,
            title: "Save Last \(snapshot.bufferDurationSeconds)s",
            subtitle: subtitle,
            tone: .prominent,
            isEnabled: snapshot.canSaveQuickReplay,
            isLoading: snapshot.isSaveInProgress,
            compactTitle: "Save \(snapshot.bufferDurationSeconds)s"
        )
    }

    private static func takeScreenshot() -> ControlTileSpec {
        ControlTileSpec(
            control: .takeScreenshot,
            title: "Take Screenshot",
            subtitle: "Current screen",
            tone: .normal,
            isEnabled: true,
            compactTitle: "Screenshot"
        )
    }

    private static func saveExtendedReplay(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        let subtitle: String
        if !snapshot.longBufferEnabled {
            subtitle = "Turned off"
        } else if snapshot.isSaveInProgress {
            subtitle = "Saving…"
        } else if !snapshot.isRecording {
            subtitle = "Buffer stopped"
        } else {
            subtitle = "Extended replay"
        }

        return ControlTileSpec(
            control: .saveExtendedReplay,
            title: extendedReplayTitle(snapshot.longBufferDurationSeconds),
            subtitle: subtitle,
            tone: .normal,
            isEnabled: snapshot.canSaveExtendedReplay,
            compactTitle: extendedReplayCompactTitle(snapshot.longBufferDurationSeconds)
        )
    }

    private static func replayBuffer(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        ControlTileSpec(
            control: .replayBuffer,
            title: snapshot.isRecording ? "Stop Buffer" : "Start Buffer",
            subtitle: snapshot.isRecording ? "Running" : "Stopped",
            tone: .normal,
            isEnabled: true,
            compactTitle: snapshot.isRecording ? "Stop Buffer" : "Start Buffer"
        )
    }

    private static func session(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        ControlTileSpec(
            control: .session,
            title: snapshot.isSessionRecording ? "Stop & Save Session" : "Record Session",
            subtitle: snapshot.isSessionRecording ? formatDurationSeconds(snapshot.sessionElapsedSeconds) : "Full recording",
            tone: snapshot.isSessionRecording ? .live : .normal,
            isEnabled: !snapshot.isSaveInProgress,
            compactTitle: snapshot.isSessionRecording ? "Stop Session" : "Record Session"
        )
    }

    private static func audioSource(
        control: HomeControl,
        title: String,
        isEnabled: Bool,
        isMuted: Bool,
        hasSecondaryAction: Bool = true
    ) -> ControlTileSpec {
        let subtitle: String
        let tone: TileTone
        if !isEnabled {
            subtitle = "Off"
            tone = .off
        } else if isMuted {
            subtitle = "Muted"
            tone = .muted
        } else {
            subtitle = "On"
            tone = .normal
        }

        return ControlTileSpec(
            control: control,
            title: title,
            subtitle: subtitle,
            tone: tone,
            isEnabled: true,
            hasSecondaryAction: hasSecondaryAction
        )
    }

    /// Mirrors the desktop's Show/Hide Camera Overlay control.
    private static func camera(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        ControlTileSpec(
            control: .camera,
            title: "Camera Overlay",
            subtitle: snapshot.isCameraOverlayEnabled ? "On" : "Off",
            tone: snapshot.isCameraOverlayEnabled ? .normal : .off,
            isEnabled: true,
            compactTitle: "Camera"
        )
    }

    private static func systemAudioSource(_ snapshot: CompanionStateSnapshot) -> ControlTileSpec {
        let subtitle: String
        let tone: TileTone
        if !snapshot.isSystemAudioEnabled {
            subtitle = "Off"
            tone = .off
        } else if snapshot.isSystemAudioMuted {
            subtitle = "Muted"
            tone = .muted
        } else if snapshot.perAppAudioEnabled {
            subtitle = "Selected app"
            tone = .normal
        } else if snapshot.mutedAudioAppsCount > 0 {
            subtitle = "On · \(snapshot.mutedAudioAppsCount) muted"
            tone = .normal
        } else {
            subtitle = "On"
            tone = .normal
        }

        return ControlTileSpec(
            control: .systemAudio,
            title: "System Audio",
            subtitle: subtitle,
            tone: tone,
            isEnabled: true,
            hasSecondaryAction: snapshot.isAudioMixingAvailable
        )
    }
}
