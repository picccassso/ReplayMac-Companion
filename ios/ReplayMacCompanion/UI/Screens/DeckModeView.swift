import SwiftUI
import AVFoundation
import Combine

public struct DeckModeView: View {
    @Environment(\.themePalette) private var palette

    public var serverName: String
    public var snapshot: CompanionStateSnapshot
    public var configuration: DeckConfiguration
    public var onUpdateConfiguration: (DeckConfiguration) -> Void
    public var onSaveReplay: () -> Void
    public var onSaveExtendedReplay: () -> Void
    public var onToggleBuffer: () -> Void
    public var onToggleSession: () -> Void
    public var onToggleMicrophone: () -> Void
    public var onToggleSystemAudio: () -> Void
    public var onToggleCamera: () -> Void
    public var onPushToMute: (Bool) -> Void
    public var onExit: () -> Void

    @State private var isPushToMutePressed = false
    @State private var showCustomizeSheet = false
    @State private var isDimmed = false
    @State private var lastInteraction = Date()
    @StateObject private var volumeMonitor = HardwareVolumeButtonMonitor()

    private static let oledAutoDimSeconds: TimeInterval = 30.0
    private let idleTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    public init(
        serverName: String,
        snapshot: CompanionStateSnapshot,
        configuration: DeckConfiguration,
        onUpdateConfiguration: @escaping (DeckConfiguration) -> Void,
        onSaveReplay: @escaping () -> Void,
        onSaveExtendedReplay: @escaping () -> Void,
        onToggleBuffer: @escaping () -> Void,
        onToggleSession: @escaping () -> Void,
        onToggleMicrophone: @escaping () -> Void,
        onToggleSystemAudio: @escaping () -> Void,
        onToggleCamera: @escaping () -> Void,
        onPushToMute: @escaping (Bool) -> Void,
        onExit: @escaping () -> Void
    ) {
        self.serverName = serverName
        self.snapshot = snapshot
        self.configuration = configuration
        self.onUpdateConfiguration = onUpdateConfiguration
        self.onSaveReplay = onSaveReplay
        self.onSaveExtendedReplay = onSaveExtendedReplay
        self.onToggleBuffer = onToggleBuffer
        self.onToggleSession = onToggleSession
        self.onToggleMicrophone = onToggleMicrophone
        self.onToggleSystemAudio = onToggleSystemAudio
        self.onToggleCamera = onToggleCamera
        self.onPushToMute = onPushToMute
        self.onExit = onExit
    }

    private var activeTiles: [DeckTileId] {
        configuration.orderedTiles.filter { tileId in
            guard configuration.isVisible(tileId) else { return false }
            switch tileId {
            case .saveExtendedReplay: return snapshot.isExtendedReplayAvailable
            case .session: return snapshot.isSessionRecordingAvailable
            case .camera: return snapshot.isCameraOverlayAvailable
            default: return true
            }
        }
    }

    public var body: some View {
        ZStack {
            GlassBackground {
                GeometryReader { geo in
                    let isLandscape = geo.size.width > geo.size.height
                    let columnsCount = isLandscape ? 4 : 2
                    let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: columnsCount)

                    VStack(spacing: 16) {
                        deckHeader

                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(activeTiles) { tileId in
                                    deckTile(for: tileId, minHeight: isLandscape ? 120 : 132)
                                }
                            }
                            .padding(.bottom, 20)
                        }
                    }
                    .padding(.horizontal, isLandscape ? 24 : 16)
                    .padding(.top, 12)
                }
            }

            if isDimmed {
                Color.black.opacity(0.92)
                    .ignoresSafeArea()
                    .overlay(
                        VStack(spacing: 8) {
                            Image(systemName: "moon.stars.fill")
                                .font(.system(size: 26))
                                .foregroundColor(Color.white.opacity(0.45))
                            Text("OLED Dimmed · Tap to wake")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Color.white.opacity(0.50))
                        }
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        registerInteraction()
                    }
                    .transition(.opacity)
            }
        }
        .simultaneousGesture(
            TapGesture().onEnded { registerInteraction() }
        )
        .onReceive(idleTimer) { now in
            guard configuration.oledAutoDimEnabled, !isDimmed else { return }
            if now.timeIntervalSince(lastInteraction) >= Self.oledAutoDimSeconds {
                withAnimation(.easeInOut(duration: 0.4)) {
                    isDimmed = true
                }
            }
        }
        .onChange(of: configuration.oledAutoDimEnabled) { enabled in
            if !enabled {
                isDimmed = false
            }
            registerInteraction()
        }
        .onAppear {
            registerInteraction()
            updateVolumeMonitor()
        }
        .onChange(of: configuration.volumeButtonSaveEnabled) { _ in
            updateVolumeMonitor()
        }
        .onDisappear {
            if isPushToMutePressed {
                isPushToMutePressed = false
                onPushToMute(false)
            }
            volumeMonitor.stop()
        }
        .sheet(isPresented: $showCustomizeSheet) {
            DeckCustomizeSheet(
                configuration: configuration,
                onUpdate: onUpdateConfiguration,
                onDismiss: { showCustomizeSheet = false }
            )
            .themed(palette)
        }
    }

    private var deckHeader: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                StatusDot(isLive: snapshot.isRecording || snapshot.isSessionRecording, size: 10)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(serverName) · Deck")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)
                        .lineLimit(1)

                    Text(HomeControlLabels.subheadline(snapshot))
                        .font(.system(size: 12.5))
                        .foregroundColor(AppColors.textSecondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            GlassButtonGroup {
                GroupIconButton(
                    systemImage: "slider.horizontal.3",
                    contentDescription: "Customize Deck",
                    tint: AppColors.textSecondary,
                    selected: false,
                    onClick: {
                        registerInteraction()
                        showCustomizeSheet = true
                    }
                )

                GroupIconButton(
                    systemImage: "xmark",
                    contentDescription: "Exit Deck Mode",
                    tint: AppColors.danger,
                    selected: false,
                    onClick: onExit
                )
            }
        }
    }

    @ViewBuilder
    private func deckTile(for tileId: DeckTileId, minHeight: CGFloat) -> some View {
        switch tileId {
        case .pushToMute:
            pushToMutePad(minHeight: minHeight)
        case .saveReplay:
            deckButton(
                title: "Save \(snapshot.bufferDurationSeconds)s",
                subtitle: snapshot.isSaveInProgress ? "Saving…" : (snapshot.canSaveQuickReplay ? "Ready" : "Buffer idle"),
                icon: "arrow.down.to.line.compact",
                tone: .prominent,
                enabled: snapshot.canSaveQuickReplay,
                isLoading: snapshot.isSaveInProgress,
                minHeight: minHeight,
                action: onSaveReplay
            )
        case .saveExtendedReplay:
            deckButton(
                title: HomeControlLabels.extendedReplayCompactTitle(snapshot.longBufferDurationSeconds),
                subtitle: snapshot.canSaveExtendedReplay ? "Extended" : "Unavailable",
                icon: "clock.arrow.circlepath",
                tone: .normal,
                enabled: snapshot.canSaveExtendedReplay,
                isLoading: false,
                minHeight: minHeight,
                action: onSaveExtendedReplay
            )
        case .replayBuffer:
            deckButton(
                title: snapshot.isRecording ? "Stop Buffer" : "Start Buffer",
                subtitle: snapshot.isRecording ? "Running" : "Stopped",
                icon: HomeControlLabels.iconFor(.replayBuffer, snapshot: snapshot),
                tone: snapshot.isRecording ? .normal : .off,
                enabled: true,
                isLoading: false,
                minHeight: minHeight,
                action: onToggleBuffer
            )
        case .session:
            deckButton(
                title: snapshot.isSessionRecording ? "Stop Session" : "Record Session",
                subtitle: snapshot.isSessionRecording ? formatDurationSeconds(snapshot.sessionElapsedSeconds) : "Full session",
                icon: HomeControlLabels.iconFor(.session, snapshot: snapshot),
                tone: snapshot.isSessionRecording ? .live : .normal,
                enabled: !snapshot.isSaveInProgress,
                isLoading: false,
                minHeight: minHeight,
                action: onToggleSession
            )
        case .microphone:
            deckButton(
                title: "Microphone",
                subtitle: !snapshot.isMicrophoneEnabled ? "Off" : (snapshot.isMicrophoneMuted ? "Muted" : "Live"),
                icon: HomeControlLabels.iconFor(.microphone, snapshot: snapshot),
                tone: !snapshot.isMicrophoneEnabled ? .off : (snapshot.isMicrophoneMuted ? .muted : .normal),
                enabled: true,
                isLoading: false,
                minHeight: minHeight,
                action: onToggleMicrophone
            )
        case .systemAudio:
            deckButton(
                title: "System Audio",
                subtitle: !snapshot.isSystemAudioEnabled ? "Off" : (snapshot.isSystemAudioMuted ? "Muted" : "Live"),
                icon: HomeControlLabels.iconFor(.systemAudio, snapshot: snapshot),
                tone: !snapshot.isSystemAudioEnabled ? .off : (snapshot.isSystemAudioMuted ? .muted : .normal),
                enabled: true,
                isLoading: false,
                minHeight: minHeight,
                action: onToggleSystemAudio
            )
        case .camera:
            deckButton(
                title: "Camera",
                subtitle: snapshot.isCameraOverlayEnabled ? "On" : "Off",
                icon: HomeControlLabels.iconFor(.camera, snapshot: snapshot),
                tone: snapshot.isCameraOverlayEnabled ? .normal : .off,
                enabled: true,
                isLoading: false,
                minHeight: minHeight,
                action: onToggleCamera
            )
        }
    }

    private func deckButton(
        title: String,
        subtitle: String,
        icon: String,
        tone: TileTone,
        enabled: Bool,
        isLoading: Bool,
        minHeight: CGFloat,
        action: @escaping () -> Void
    ) -> some View {
        let isProminent = tone == .prominent
        let isLive = tone == .live
        let fgTitle: Color = isProminent ? palette.onAccentColor : (isLive ? .white : AppColors.textPrimary)
        let fgSubtitle: Color = isProminent ? palette.onAccentColor.opacity(0.78) : (isLive ? Color.white.opacity(0.82) : AppColors.textSecondary)
        let iconColor: Color = {
            if isProminent { return palette.onAccentColor }
            if isLive { return .white }
            if tone == .muted { return AppColors.warning }
            if tone == .off { return AppColors.textSecondary }
            return palette.accentColor
        }()

        return Button {
            registerInteraction()
            CompanionHaptics.tap()
            action()
        } label: {
            VStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: iconColor))
                        .scaleEffect(1.2)
                        .frame(height: 30)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundColor(iconColor)
                        .frame(height: 30)
                }

                VStack(spacing: 3) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(fgTitle)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(subtitle)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(fgSubtitle)
                        .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: minHeight)
            .modifier(DeckTileBackgroundModifier(tone: tone))
        }
        .disabled(!enabled || isLoading)
        .buttonStyle(GlassPressableStyle(enabled: enabled && !isLoading))
    }

    private func pushToMutePad(minHeight: CGFloat) -> some View {
        VStack(spacing: 10) {
            Image(systemName: isPushToMutePressed ? "mic.slash.fill" : "mic.badge.xmark")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(isPushToMutePressed ? .white : AppColors.warning)
                .frame(height: 30)

            VStack(spacing: 3) {
                Text("Push-to-Mute")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(isPushToMutePressed ? .white : AppColors.textPrimary)
                    .lineLimit(1)

                Text(isPushToMutePressed ? "Muting Mic…" : "Hold to Mute")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(isPushToMutePressed ? Color.white.opacity(0.85) : AppColors.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .glass(
            cornerRadius: AppRadii.medium,
            tint: isPushToMutePressed ? AppColors.warning : AppColors.warning.opacity(0.14)
        )
        .scaleEffect(isPushToMutePressed ? 0.96 : 1.0)
        .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isPushToMutePressed)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    registerInteraction()
                    if !isPushToMutePressed {
                        isPushToMutePressed = true
                        CompanionHaptics.tap()
                        onPushToMute(true)
                    }
                }
                .onEnded { _ in
                    registerInteraction()
                    if isPushToMutePressed {
                        isPushToMutePressed = false
                        CompanionHaptics.tap()
                        onPushToMute(false)
                    }
                }
        )
        .accessibilityLabel("Hold to mute microphone")
    }

    private func registerInteraction() {
        lastInteraction = Date()
        if isDimmed {
            withAnimation(.easeOut(duration: 0.2)) {
                isDimmed = false
            }
        }
    }

    private func updateVolumeMonitor() {
        if configuration.volumeButtonSaveEnabled {
            volumeMonitor.start {
                registerInteraction()
                CompanionHaptics.tap()
                onSaveReplay()
            }
        } else {
            volumeMonitor.stop()
        }
    }
}

private struct DeckTileBackgroundModifier: ViewModifier {
    let tone: TileTone

    func body(content: Content) -> some View {
        switch tone {
        case .prominent:
            content.accentPanel(cornerRadius: AppRadii.medium)
        case .live:
            content.glass(cornerRadius: AppRadii.medium, tint: AppColors.danger, rimAlpha: 0.4)
        default:
            content.glass(cornerRadius: AppRadii.medium)
        }
    }
}

private struct DeckCustomizeSheet: View {
    @Environment(\.themePalette) private var palette

    @State private var draft: DeckConfiguration
    let onUpdate: (DeckConfiguration) -> Void
    let onDismiss: () -> Void

    init(
        configuration: DeckConfiguration,
        onUpdate: @escaping (DeckConfiguration) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self._draft = State(initialValue: configuration)
        self.onUpdate = onUpdate
        self.onDismiss = onDismiss
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Deck Features") {
                    Toggle("OLED Auto-Dim (30s idle)", isOn: $draft.oledAutoDimEnabled)
                    Toggle("Volume Button Saves Replay", isOn: $draft.volumeButtonSaveEnabled)
                }

                Section("Tiles & Order") {
                    ForEach(draft.orderedTiles) { tile in
                        HStack {
                            Image(systemName: tile.systemImage)
                                .foregroundColor(palette.accentColor)
                                .frame(width: 24)
                            Text(tile.displayName)
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { draft.isVisible(tile) },
                                set: { draft.setVisible(tile, visible: $0) }
                            ))
                            .labelsHidden()
                        }
                    }
                    .onMove { source, destination in
                        draft.orderedTiles.move(fromOffsets: source, toOffset: destination)
                    }
                }

                Section {
                    Button("Reset to Default", role: .destructive) {
                        draft = .default
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Customize Deck")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onUpdate(draft)
                        onDismiss()
                    }
                }
            }
        }
    }
}

private final class HardwareVolumeButtonMonitor: ObservableObject {
    private var observation: NSKeyValueObservation?
    private var lastTriggerDate: Date = .distantPast
    private var ignoreInitialObservation = true

    func start(onTrigger: @escaping () -> Void) {
        stop()
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, options: [.mixWithOthers])
        try? session.setActive(true)
        ignoreInitialObservation = true

        observation = session.observe(\.outputVolume, options: [.old, .new]) { [weak self] _, change in
            guard let self else { return }
            if self.ignoreInitialObservation {
                self.ignoreInitialObservation = false
                return
            }
            guard let oldVal = change.oldValue, let newVal = change.newValue, abs(oldVal - newVal) > 0.001 else {
                return
            }
            let now = Date()
            guard now.timeIntervalSince(self.lastTriggerDate) >= 0.8 else { return }
            self.lastTriggerDate = now
            DispatchQueue.main.async {
                onTrigger()
            }
        }
    }

    func stop() {
        observation?.invalidate()
        observation = nil
    }

    deinit {
        stop()
    }
}
