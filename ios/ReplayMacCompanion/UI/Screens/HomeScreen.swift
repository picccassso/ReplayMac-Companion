import SwiftUI

public struct HomeScreen: View {
    public var connectionState: ConnectionState
    public var snapshot: CompanionStateSnapshot
    public var thumbnails: [String: String]
    /// Shows the demo banner, so sample data can't pass for a real Mac.
    public var isDemo: Bool
    public var keepScreenAwake: Bool
    public var actionFeedback: CompanionActionFeedbackMessage?
    public var onDismissActionFeedback: () -> Void
    public var onToggleKeepScreenAwake: () -> Void
    public var onDisconnect: () -> Void
    public var onSaveReplay: () -> Void
    public var onSaveReplayDuration: (Int) -> Void
    public var onTakeScreenshot: () -> Void
    public var onSaveExtendedReplay: () -> Void
    public var onToggleBuffer: () -> Void
    public var onToggleSession: () -> Void
    public var onToggleMicrophone: () -> Void
    public var onToggleSystemAudio: () -> Void
    public var onToggleCamera: () -> Void
    public var onOpenAudioMixer: () -> Void
    public var onOpenCaptureSetup: () -> Void
    public var onClipSelected: (CompanionClipSummary) -> Void
    public var onOpenTutorial: () -> Void
    public var onOpenAppearance: () -> Void

    public init(
        connectionState: ConnectionState,
        snapshot: CompanionStateSnapshot,
        thumbnails: [String: String],
        isDemo: Bool = false,
        keepScreenAwake: Bool,
        actionFeedback: CompanionActionFeedbackMessage? = nil,
        onDismissActionFeedback: @escaping () -> Void = {},
        onToggleKeepScreenAwake: @escaping () -> Void,
        onDisconnect: @escaping () -> Void,
        onSaveReplay: @escaping () -> Void,
        onSaveReplayDuration: @escaping (Int) -> Void = { _ in },
        onTakeScreenshot: @escaping () -> Void = {},
        onSaveExtendedReplay: @escaping () -> Void,
        onToggleBuffer: @escaping () -> Void,
        onToggleSession: @escaping () -> Void,
        onToggleMicrophone: @escaping () -> Void,
        onToggleSystemAudio: @escaping () -> Void,
        onToggleCamera: @escaping () -> Void,
        onOpenAudioMixer: @escaping () -> Void = {},
        onOpenCaptureSetup: @escaping () -> Void = {},
        onClipSelected: @escaping (CompanionClipSummary) -> Void,
        onOpenTutorial: @escaping () -> Void = {},
        onOpenAppearance: @escaping () -> Void = {}
    ) {
        self.connectionState = connectionState
        self.snapshot = snapshot
        self.thumbnails = thumbnails
        self.isDemo = isDemo
        self.keepScreenAwake = keepScreenAwake
        self.actionFeedback = actionFeedback
        self.onDismissActionFeedback = onDismissActionFeedback
        self.onToggleKeepScreenAwake = onToggleKeepScreenAwake
        self.onDisconnect = onDisconnect
        self.onSaveReplay = onSaveReplay
        self.onSaveReplayDuration = onSaveReplayDuration
        self.onTakeScreenshot = onTakeScreenshot
        self.onSaveExtendedReplay = onSaveExtendedReplay
        self.onToggleBuffer = onToggleBuffer
        self.onToggleSession = onToggleSession
        self.onToggleMicrophone = onToggleMicrophone
        self.onToggleSystemAudio = onToggleSystemAudio
        self.onToggleCamera = onToggleCamera
        self.onOpenAudioMixer = onOpenAudioMixer
        self.onOpenCaptureSetup = onOpenCaptureSetup
        self.onClipSelected = onClipSelected
        self.onOpenTutorial = onOpenTutorial
        self.onOpenAppearance = onOpenAppearance
    }

    private var serverName: String {
        if case .connected(let sName, _, _, _, _, _) = connectionState {
            return sName
        }
        return "ReplayCap"
    }

    private var deviceName: String? {
        if case .connected(_, _, _, _, _, let dName) = connectionState {
            return dName
        }
        return nil
    }

    private func handleControl(_ control: HomeControl) {
        switch control {
        case .saveReplay:
            onSaveReplay()
        case .takeScreenshot:
            onTakeScreenshot()
        case .saveExtendedReplay:
            onSaveExtendedReplay()
        case .replayBuffer:
            onToggleBuffer()
        case .session:
            onToggleSession()
        case .microphone:
            onToggleMicrophone()
        case .systemAudio:
            onToggleSystemAudio()
        case .camera:
            onToggleCamera()
        }
    }

    public var body: some View {
        GlassBackground {
            GeometryReader { geo in
                let isLandscape = geo.size.width > geo.size.height
                let isCompactLandscape = isLandscape && (geo.size.height < 500 || geo.size.width < 960)
                let isCompact = isLandscape ? isCompactLandscape : (geo.size.width < 430)
                let horizontalPadding: CGFloat = isLandscape ? 24 : 16

                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        if isDemo {
                            // Pinned above the scrolling content, so it never scrolls out of sight.
                            DemoModeBanner(onExit: onDisconnect)
                                .padding(.horizontal, horizontalPadding)
                                .padding(.top, 8)
                        }

                        ScrollView {
                            VStack(spacing: 16) {
                                HomeTopBar(
                                    serverName: serverName,
                                    deviceName: deviceName,
                                    keepScreenAwake: keepScreenAwake,
                                    onToggleKeepScreenAwake: onToggleKeepScreenAwake,
                                    onOpenTutorial: onOpenTutorial,
                                    onOpenAppearance: onOpenAppearance,
                                    onDisconnect: onDisconnect
                                )

                                if isLandscape {
                                    let availableWidth = max(0, geo.size.width - (horizontalPadding * 2) - 16)
                                    let statusWidth: CGFloat = isCompactLandscape
                                        ? max(270, min(340, availableWidth * 0.43))
                                        : max(300, min(420, availableWidth * 0.38))

                                    HStack(alignment: .top, spacing: 16) {
                                        StatusCard(
                                            snapshot: snapshot,
                                            onToggleBuffer: onToggleBuffer,
                                            onOpenCaptureSetup: onOpenCaptureSetup
                                        )
                                        .frame(width: statusWidth)

                                        ControlGrid(
                                            snapshot: snapshot,
                                            columns: isCompactLandscape ? 2 : 3,
                                            isCompact: isCompact,
                                            onControl: handleControl,
                                            onSaveReplayDuration: onSaveReplayDuration,
                                            onOpenAudioMixer: onOpenAudioMixer
                                        )
                                        .frame(maxWidth: .infinity)
                                    }
                                } else {
                                    VStack(spacing: 16) {
                                        StatusCard(
                                            snapshot: snapshot,
                                            onToggleBuffer: onToggleBuffer,
                                            onOpenCaptureSetup: onOpenCaptureSetup
                                        )

                                        ControlGrid(
                                            snapshot: snapshot,
                                            columns: 2,
                                            isCompact: isCompact,
                                            onControl: handleControl,
                                            onSaveReplayDuration: onSaveReplayDuration,
                                            onOpenAudioMixer: onOpenAudioMixer
                                        )
                                    }
                                }

                                SessionClipsSection(
                                    recentClips: snapshot.recentClips,
                                    thumbnails: thumbnails,
                                    onClipSelected: onClipSelected
                                )
                            }
                            .padding(.horizontal, horizontalPadding)
                            .padding(.top, 8)
                            .padding(.bottom, 24)
                        }
                    }

                    if let feedback = actionFeedback {
                        ActionFeedbackToast(feedback: feedback, onDismiss: onDismissActionFeedback)
                            .padding(.horizontal, horizontalPadding)
                            .padding(.top, isDemo ? 74 : 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .zIndex(10)
                    }
                }
                .animation(.spring(response: 0.32, dampingFraction: 0.85), value: actionFeedback?.id)
            }
        }
    }
}

// MARK: - Action Feedback Toast

private struct ActionFeedbackToast: View {
    @Environment(\.themePalette) private var palette

    let feedback: CompanionActionFeedbackMessage
    let onDismiss: () -> Void

    private var iconName: String {
        switch feedback.parsedKind {
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private var iconColor: Color {
        switch feedback.parsedKind {
        case .success: return AppColors.success
        case .error: return AppColors.danger
        case .info: return palette.accentColor
        }
    }

    private var tintColor: Color {
        switch feedback.parsedKind {
        case .success: return AppColors.success.opacity(0.18)
        case .error: return AppColors.danger.opacity(0.20)
        case .info: return palette.elevatedSurface
        }
    }

    var body: some View {
        Button(action: onDismiss) {
            HStack(spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(iconColor)

                VStack(alignment: .leading, spacing: 2) {
                    if !feedback.title.isEmpty {
                        Text(feedback.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    }

                    if !feedback.message.isEmpty {
                        Text(feedback.message)
                            .font(.system(size: 12.5))
                            .foregroundColor(AppColors.textSecondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 4)

                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(AppColors.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .glass(cornerRadius: AppRadii.medium, tint: tintColor)
            .shadow(color: Color.black.opacity(0.20), radius: 12, y: 4)
        }
        .buttonStyle(GlassPressableStyle())
    }
}

// MARK: - Top Bar

private struct HomeTopBar: View {
    let serverName: String
    var deviceName: String? = nil
    let keepScreenAwake: Bool
    let onToggleKeepScreenAwake: () -> Void
    let onOpenTutorial: () -> Void
    let onOpenAppearance: () -> Void
    let onDisconnect: () -> Void

    private var deviceStatusText: String {
        if let deviceName, !deviceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Connected • \(deviceName)"
        }
        return "Connected"
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(serverName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(AppColors.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(AppColors.success)
                        .frame(width: 7, height: 7)

                    Text(deviceStatusText)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColors.textSecondary)
                }
            }
            .padding(.leading, 4)

            Spacer()

            GlassButtonGroup {
                GroupIconButton(
                    systemImage: "paintbrush.fill",
                    contentDescription: "Appearance",
                    tint: AppColors.textSecondary,
                    selected: false,
                    onClick: onOpenAppearance
                )

                GroupIconButton(
                    systemImage: "lightbulb.fill",
                    contentDescription: keepScreenAwake ? "Deck mode on" : "Deck mode off",
                    tint: AppColors.textSecondary,
                    selected: keepScreenAwake,
                    onClick: onToggleKeepScreenAwake
                )

                GroupIconButton(
                    systemImage: "questionmark.circle",
                    contentDescription: "Quick guide",
                    tint: AppColors.textSecondary,
                    selected: false,
                    onClick: onOpenTutorial
                )

                GroupIconButton(
                    systemImage: "power",
                    contentDescription: "Disconnect",
                    tint: AppColors.danger,
                    selected: false,
                    onClick: onDisconnect
                )
            }
        }
    }
}

// MARK: - Status Card

private struct StatusCard: View {
    @Environment(\.themePalette) private var palette

    let snapshot: CompanionStateSnapshot
    let onToggleBuffer: () -> Void
    let onOpenCaptureSetup: () -> Void

    var body: some View {
        GlassCard(cornerRadius: AppRadii.large) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    StatusDot(isLive: snapshot.isRecording || snapshot.isSessionRecording)
                        .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(HomeControlLabels.headline(snapshot))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        Text(HomeControlLabels.subheadline(snapshot))
                            .font(.system(size: 13))
                            .foregroundColor(AppColors.textSecondary)
                            .lineLimit(nil)
                            .minimumScaleFactor(0.85)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    BufferToggleButton(isRunning: snapshot.isRecording, onClick: {
                        CompanionHaptics.tap()
                        onToggleBuffer()
                    })
                    .padding(.top, 1)
                }

                if snapshot.isRecording {
                    DualProgressMeters(
                        bufferedSeconds: snapshot.bufferedSeconds,
                        bufferDurationSeconds: snapshot.bufferDurationSeconds,
                        bufferMemoryFormatted: snapshot.bufferMemoryFormatted,
                        longBufferEnabled: snapshot.longBufferEnabled,
                        extendedBufferElapsedSeconds: snapshot.extendedBufferElapsedSeconds,
                        longBufferDurationSeconds: snapshot.longBufferDurationSeconds
                    )
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                if let autoRecordLabel = HomeControlLabels.autoRecordStatusLabel(snapshot) {
                    HStack(spacing: 6) {
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(snapshot.activeGameName != nil ? AppColors.success : palette.accentColor)

                        Text(autoRecordLabel)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(AppColors.textPrimary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(AppColors.controlPillBackground, in: Capsule())
                }

                if !snapshot.warnings.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(snapshot.warnings, id: \.self) { warning in
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(AppColors.warning)

                                Text(warning)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(AppColors.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(AppColors.warning.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                }

                if let setupLabel = HomeControlLabels.setupPillLabel(snapshot) {
                    Button(action: {
                        CompanionHaptics.tap()
                        onOpenCaptureSetup()
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "display")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(palette.accentColor)

                            Text(setupLabel)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(AppColors.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.tail)

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(AppColors.textSecondary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(AppColors.controlPillBackground, in: Capsule())
                    }
                    .buttonStyle(GlassPressableStyle())
                }
            }
            .padding(18)
            .animation(.easeInOut(duration: 0.25), value: snapshot.isRecording)
        }
    }
}

private struct BufferToggleButton: View {
    let isRunning: Bool
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            HStack(spacing: 6) {
                Image(systemName: isRunning ? "stop.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(AppColors.danger)

                if isRunning {
                    Text("Stop Buffer")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AppColors.danger)
                }
            }
            .padding(.horizontal, isRunning ? 12 : 10)
            .padding(.vertical, 8)
            .background(AppColors.dangerContainer, in: Capsule())
        }
        .buttonStyle(GlassPressableStyle())
    }
}

// MARK: - Control Grid

private struct ControlGrid: View {
    @Environment(\.themePalette) private var palette

    let snapshot: CompanionStateSnapshot
    let columns: Int
    var isCompact: Bool = false
    let onControl: (HomeControl) -> Void
    let onSaveReplayDuration: (Int) -> Void
    let onOpenAudioMixer: () -> Void

    private var presetDurations: [Int] {
        [15, 60].filter { $0 != snapshot.bufferDurationSeconds }
    }

    var body: some View {
        let tiles = HomeControlLabels.tiles(snapshot)
        let spacing: CGFloat = isCompact ? 10 : 12
        let gridColumns = Array(
            repeating: GridItem(.flexible(minimum: isCompact ? 110 : 130), spacing: spacing),
            count: columns
        )

        // A tile left alone on the last row spans it, rather than sitting in
        // half of it (the camera tile makes seven).
        let trailing = tiles.count % columns == 1 ? tiles.last : nil
        let gridTiles = trailing == nil ? tiles : Array(tiles.dropLast())

        VStack(spacing: spacing) {
            LazyVGrid(columns: gridColumns, spacing: spacing) {
                ForEach(0..<gridTiles.count, id: \.self) { index in
                    tile(gridTiles[index])
                }
            }
            if let trailing {
                tile(trailing)
            }

            if snapshot.isQuickSavePresetsAvailable && snapshot.isRecording {
                quickSavePresetsBar
            }
        }
    }

    @ViewBuilder
    private func tile(_ spec: ControlTileSpec) -> some View {
        let baseTile = ActionTile(
            title: spec.title,
            subtitle: spec.subtitle,
            systemImage: HomeControlLabels.iconFor(spec.control, snapshot: snapshot),
            tone: spec.tone,
            isEnabled: spec.isEnabled,
            isLoading: spec.isLoading,
            minHeight: isCompact ? 54 : 64,
            isCompact: isCompact,
            compactTitle: spec.compactTitle,
            onSecondaryClick: spec.hasSecondaryAction ? onOpenAudioMixer : nil,
            onClick: { onControl(spec.control) }
        )

        if spec.control == .saveReplay && snapshot.isQuickSavePresetsAvailable {
            baseTile.contextMenu {
                Button {
                    CompanionHaptics.tap()
                    onSaveReplayDuration(15)
                } label: {
                    Label("Save Last 15s", systemImage: "15.circle")
                }

                Button {
                    CompanionHaptics.tap()
                    onSaveReplayDuration(60)
                } label: {
                    Label("Save Last 60s", systemImage: "60.circle")
                }

                Button {
                    CompanionHaptics.tap()
                    onControl(.saveReplay)
                } label: {
                    Label("Save Default (\(snapshot.bufferDurationSeconds)s)", systemImage: "arrow.down.to.line.compact")
                }
            }
        } else {
            baseTile
        }
    }

    private var quickSavePresetsBar: some View {
        HStack(spacing: 8) {
            Text("Quick Save")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(AppColors.textSecondary)

            ForEach(presetDurations, id: \.self) { seconds in
                Button {
                    CompanionHaptics.tap()
                    onSaveReplayDuration(seconds)
                } label: {
                    Text("\(seconds)s")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(snapshot.canSaveQuickReplay ? palette.accentColor : AppColors.textTertiary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            snapshot.canSaveQuickReplay
                                ? palette.accentColor.opacity(0.14)
                                : AppColors.controlPillBackground,
                            in: Capsule()
                        )
                }
                .disabled(!snapshot.canSaveQuickReplay)
                .buttonStyle(GlassPressableStyle(enabled: snapshot.canSaveQuickReplay))
            }

            Spacer()
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Session Clips Section

private struct SessionClipsSection: View {
    let recentClips: [CompanionClipSummary]
    let thumbnails: [String: String]
    let onClipSelected: (CompanionClipSummary) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "This Session") {
                if !recentClips.isEmpty {
                    Text("\(recentClips.count) saved")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(AppColors.textSecondary)
                }
            }

            if recentClips.isEmpty {
                GlassCard(cornerRadius: AppRadii.medium, tint: AppColors.surfaceGlassSubtle) {
                    Text("Clips and screenshots you save appear here until you quit ReplayCap.")
                        .font(.system(size: 13))
                        .foregroundColor(AppColors.textSecondary)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                GlassCard(cornerRadius: AppRadii.medium) {
                    VStack(spacing: 0) {
                        ForEach(Array(recentClips.enumerated()), id: \.element.id) { index, clip in
                            RecentClipItem(
                                clip: clip,
                                thumbnailBase64: thumbnails[clip.id],
                                onClick: { onClipSelected(clip) }
                            )

                            if index < recentClips.count - 1 {
                                RowSeparator(startIndent: 122)
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 4)
    }
}
