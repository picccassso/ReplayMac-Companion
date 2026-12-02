import Foundation
import Combine
import SwiftUI
import UIKit

@MainActor
public final class CompanionViewModel: ObservableObject {
    public let repository: CompanionRepository

    @Published public var connectionState: ConnectionState = .disconnected
    @Published public var snapshot: CompanionStateSnapshot = .empty
    @Published public var thumbnails: [String: String] = [:]
    /// True while the demo Mac stands in for ReplayCap.
    @Published public var isDemo: Bool = false
    @Published public var discoveredMacs: [DiscoveredMac] = []
    @Published public var previouslyConnectedItems: [PreviouslyConnectedItem] = []
    @Published public var filteredDiscoveredMacs: [DiscoveredMac] = []
    @Published public var isDiscovering: Bool = false
    @Published public var isLocalNetworkDenied: Bool = false
    @Published public var keepScreenAwake: Bool = false
    @Published public var hasSeenOnboarding: Bool = false
    @Published public var showTutorialDialog: Bool = false
    @Published public var showAudioMixerSheet: Bool = false
    @Published public var showCaptureSetupSheet: Bool = false
    @Published public var showAppearanceSheet: Bool = false
    @Published public var showQRScannerSheet: Bool = false
    @Published public var showDeckMode: Bool = false
    @Published public var palette: ThemePalette = .default
    @Published public var macTheme: CompanionTheme? = nil
    @Published public var matchMacTheme: Bool = true
    @Published public var selectedClip: CompanionClipSummary? = nil
    @Published public var audioLevels: CompanionAudioLevelsMessage = CompanionAudioLevelsMessage()
    @Published public var actionFeedback: CompanionActionFeedbackMessage? = nil
    @Published public var clipMediaResponse: CompanionClipMediaResponse? = nil
    @Published public var deckConfiguration: DeckConfiguration = .default
    @Published public var manualHost: String = ""
    @Published public var manualPort: String = "7375"

    private let deckStore: DeckCustomizationStore
    private var cancellables = Set<AnyCancellable>()
    private var previousSaveStatus: String = "idle"
    private var feedbackDismissTask: Task<Void, Never>?

    public init(
        repository: CompanionRepository,
        deckStore: DeckCustomizationStore = DeckCustomizationStore()
    ) {
        self.repository = repository
        self.deckStore = deckStore

        self.manualHost = repository.getLastConnectedHost() ?? ""
        self.manualPort = String(repository.getLastConnectedPort())
        self.keepScreenAwake = repository.currentKeepScreenAwake
        self.showDeckMode = repository.currentKeepScreenAwake
        self.hasSeenOnboarding = repository.currentHasSeenOnboarding
        self.showTutorialDialog = !repository.currentHasSeenOnboarding
        self.deckConfiguration = deckStore.load()
        // Set before the first frame, so a cold launch never flashes the default look.
        self.macTheme = repository.currentMacTheme
        self.matchMacTheme = repository.currentMatchMacTheme
        self.palette = ThemeResolver.resolve(theme: repository.currentMacTheme, matchMac: repository.currentMatchMacTheme)

        bindRepository()
        bindAppLifecycle()

        // willEnterForeground doesn't fire on a cold launch, so start the way a return to the app does.
        repository.onAppForegrounded()
    }

    private func bindRepository() {
        repository.connectionState
            .receive(on: DispatchQueue.main)
            .assign(to: &$connectionState)

        repository.snapshot
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newSnapshot in
                guard let self = self else { return }
                if let outcome = CompanionHaptics.saveTransitionOutcome(
                    previousStatus: self.previousSaveStatus,
                    newStatus: newSnapshot.saveStatus
                ) {
                    CompanionHaptics.performOutcome(outcome)
                }
                self.previousSaveStatus = newSnapshot.saveStatus
                self.snapshot = newSnapshot
                if let selected = self.selectedClip,
                   let updated = newSnapshot.recentClips.first(where: { $0.id == selected.id }) {
                    self.selectedClip = updated
                }
            }
            .store(in: &cancellables)

        repository.audioLevels
            .receive(on: DispatchQueue.main)
            .assign(to: &$audioLevels)

        repository.actionFeedback
            .receive(on: DispatchQueue.main)
            .sink { [weak self] feedback in
                guard let self else { return }
                self.presentActionFeedback(feedback)
            }
            .store(in: &cancellables)

        repository.clipMedia
            .receive(on: DispatchQueue.main)
            .assign(to: &$clipMediaResponse)

        repository.thumbnails
            .receive(on: DispatchQueue.main)
            .assign(to: &$thumbnails)

        repository.isDemoActive
            .receive(on: DispatchQueue.main)
            .assign(to: &$isDemo)

        repository.discoveredMacs
            .receive(on: DispatchQueue.main)
            .assign(to: &$discoveredMacs)

        Publishers.CombineLatest(repository.previouslyConnectedMacs, repository.discoveredMacs)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] savedMacs, discovered in
                guard let self = self else { return }

                self.previouslyConnectedItems = savedMacs.map { mac in
                    let onlineMatch = discovered.first { mac.isSameMacAs($0) }
                    let onlineEndpoint = onlineMatch.map { MacEndpoint(host: $0.host, port: $0.port) }
                    return PreviouslyConnectedItem(
                        mac: mac,
                        isOnline: onlineMatch != nil,
                        onlineEndpoint: onlineEndpoint
                    )
                }

                self.filteredDiscoveredMacs = discovered.filter { disc in
                    !savedMacs.contains { $0.isSameMacAs(disc) }
                }
            }
            .store(in: &cancellables)

        repository.isDiscovering
            .receive(on: DispatchQueue.main)
            .assign(to: &$isDiscovering)

        repository.localNetworkDenied
            .receive(on: DispatchQueue.main)
            .assign(to: &$isLocalNetworkDenied)

        repository.keepScreenAwake
            .receive(on: DispatchQueue.main)
            .assign(to: &$keepScreenAwake)

        repository.hasSeenOnboarding
            .receive(on: DispatchQueue.main)
            .assign(to: &$hasSeenOnboarding)

        repository.palette
            .receive(on: DispatchQueue.main)
            .sink { [weak self] newPalette in
                guard let self = self, newPalette != self.palette else { return }
                // A quick crossfade when the Mac's theme changes live; instant with Reduce Motion.
                let animation: Animation? = UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.35)
                withAnimation(animation) {
                    self.palette = newPalette
                }
            }
            .store(in: &cancellables)

        repository.macTheme
            .receive(on: DispatchQueue.main)
            .assign(to: &$macTheme)

        repository.matchMacTheme
            .receive(on: DispatchQueue.main)
            .assign(to: &$matchMacTheme)
    }

    private func bindAppLifecycle() {
        NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)
            .sink { [weak self] _ in
                self?.repository.onAppForegrounded()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in
                self?.repository.onAppBackgrounded()
            }
            .store(in: &cancellables)
    }

    public func setMatchMacTheme(_ match: Bool) {
        repository.setMatchMacTheme(match)
    }

    public func setSystemColorScheme(_ scheme: ColorScheme) {
        repository.setSystemColorScheme(scheme)
    }

    public func selectDemoAtmosphere(_ atmosphereId: String) {
        repository.selectDemoAtmosphere(atmosphereId)
    }

    public func openQRScanner() {
        showQRScannerSheet = true
    }

    public func dismissQRScanner() {
        showQRScannerSheet = false
    }

    public func connectWithQRCode(_ uri: QRPairingURI) {
        showQRScannerSheet = false
        guard let firstHost = uri.hosts.first else { return }
        manualHost = firstHost
        manualPort = String(uri.port)
        repository.connectWithFallback(hosts: uri.hosts, port: uri.port)
    }

    public var connectedHost: String? {
        if case .connected(_, _, let host, _, _, _) = connectionState {
            return host
        }
        return nil
    }

    public func openTutorial() {
        showTutorialDialog = true
    }

    public func dismissTutorial() {
        showTutorialDialog = false
        repository.setHasSeenOnboarding(true)
    }

    public func setManualHost(_ host: String) {
        manualHost = host
    }

    public func setManualPort(_ port: String) {
        manualPort = port
    }

    public func dismissError() {
        repository.clearError()
    }

    public func refreshDiscovery() {
        repository.clearError()
        repository.restartDiscovery()
    }

    public func connect(host: String, portStr: String) {
        let port = Int(portStr.trimmingCharacters(in: .whitespacesAndNewlines))
            .flatMap { (1...65535).contains($0) ? $0 : nil } ?? CompanionWebSocketClient.defaultPort
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        manualHost = trimmedHost
        manualPort = String(port)
        repository.connect(host: trimmedHost, port: port)
    }

    public func connectRememberedMac(_ item: PreviouslyConnectedItem) {
        if let endpoint = item.onlineEndpoint ?? item.mac.networkEndpoint {
            connect(host: endpoint.host, portStr: String(endpoint.port))
        }
    }

    public func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    public func forgetMac(_ mac: RememberedMac) {
        repository.forgetMac(mac)
    }

    public func disconnect() {
        repository.disconnect()
    }

    public func startDemo() {
        repository.startDemo()
    }

    public func saveReplay() {
        repository.saveReplay()
    }

    public func saveReplayDuration(_ durationSeconds: Int) {
        repository.saveReplayDuration(durationSeconds)
    }

    public func saveExtendedReplay() {
        repository.saveExtendedReplay()
    }

    public func toggleBuffer() {
        repository.toggleBuffer()
    }

    public func toggleSession() {
        repository.toggleSession()
    }

    public func toggleMicrophone() {
        repository.toggleMicrophone()
    }

    public func toggleSystemAudio() {
        repository.toggleSystemAudio()
    }

    public func toggleCamera() {
        repository.toggleCamera()
    }

    public func toggleCursor() {
        repository.toggleCursor()
    }

    public func toggleAutoRecordGames() {
        repository.toggleAutoRecordGames()
    }

    public func takeScreenshot() {
        repository.takeScreenshot()
    }

    public func selectClip(_ clip: CompanionClipSummary?) {
        selectedClip = clip
        repository.clearClipMediaResponse()
        if let clip = clip {
            repository.requestThumbnail(clip.id)
        }
    }

    public func revealClip(_ clipId: String) {
        repository.revealClip(clipId)
    }

    public func deleteClip(_ clipId: String) {
        repository.deleteClip(clipId)
        if selectedClip?.id == clipId {
            selectedClip = nil
        }
    }

    public func trimClip(_ clipId: String) {
        repository.trimClip(clipId)
    }

    public func copyClip(_ clipId: String) {
        repository.copyClip(clipId)
    }

    public func toggleClipFavorite(_ clipId: String) {
        repository.toggleClipFavorite(clipId)
    }

    public func updateClipMetadata(clipId: String, isFavorite: Bool? = nil, tags: [String]? = nil, note: String? = nil) {
        repository.updateClipMetadata(clipId: clipId, isFavorite: isFavorite, tags: tags, note: note)
    }

    public func renameClip(clipId: String, newName: String) {
        repository.renameClip(clipId: clipId, newName: newName)
    }

    public func requestClipMedia(_ clipId: String) {
        repository.requestClipMedia(clipId)
    }

    public func clearClipMediaResponse() {
        repository.clearClipMediaResponse()
    }

    public func setMicrophoneVolume(_ volume: Double, isFinal: Bool = true) {
        repository.setMicrophoneVolume(volume, isFinal: isFinal)
    }

    public func setSystemAudioVolume(_ volume: Double, isFinal: Bool = true) {
        repository.setSystemAudioVolume(volume, isFinal: isFinal)
    }

    public func subscribeAudioLevels() {
        repository.subscribeAudioLevels()
    }

    public func unsubscribeAudioLevels() {
        repository.unsubscribeAudioLevels()
    }

    public func toggleAppMute(_ bundleId: String) {
        repository.toggleAppMute(bundleId)
    }

    public func unmuteAllApps() {
        repository.unmuteAllApps()
    }

    public func selectDisplay(_ displayId: String) {
        repository.selectDisplay(displayId)
    }

    public func applyProfile(_ profileId: String) {
        repository.applyProfile(profileId)
    }

    public func setCameraLayout(position: String? = nil, size: String? = nil) {
        repository.setCameraLayout(position: position, size: size)
    }

    public func pushToMute(active: Bool) {
        repository.pushToMute(active: active)
    }

    public func openAudioMixer() {
        showAudioMixerSheet = true
    }

    public func dismissAudioMixer() {
        showAudioMixerSheet = false
    }

    public func openAppearance() {
        showAppearanceSheet = true
    }

    public func dismissAppearance() {
        showAppearanceSheet = false
    }

    public func openCaptureSetup() {
        showCaptureSetupSheet = true
    }

    public func dismissCaptureSetup() {
        showCaptureSetupSheet = false
    }

    public func setKeepScreenAwake(_ enabled: Bool) {
        repository.setKeepScreenAwake(enabled)
        showDeckMode = enabled
    }

    public func exitDeckMode() {
        showDeckMode = false
        repository.setKeepScreenAwake(false)
    }

    public func updateDeckConfiguration(_ config: DeckConfiguration) {
        deckConfiguration = config
        deckStore.save(config)
    }

    public func dismissActionFeedback() {
        feedbackDismissTask?.cancel()
        feedbackDismissTask = nil
        actionFeedback = nil
        repository.dismissActionFeedback()
    }

    private func presentActionFeedback(_ feedback: CompanionActionFeedbackMessage?) {
        feedbackDismissTask?.cancel()
        feedbackDismissTask = nil
        actionFeedback = feedback
        guard let feedback else { return }

        switch feedback.parsedKind {
        case .success:
            CompanionHaptics.performOutcome(.success)
        case .error:
            CompanionHaptics.performOutcome(.failure)
        case .info:
            CompanionHaptics.tap()
        }

        feedbackDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled, let self else { return }
            self.actionFeedback = nil
            self.repository.dismissActionFeedback()
        }
    }
}
