import Foundation
import Combine

/// A pretend ReplayCap that lives in memory, so the app can be tried without
/// a Mac. It speaks the same events as the socket and never touches the
/// network, the Keychain or the remembered Macs.
public final class DemoCompanionSession: CompanionLink, @unchecked Sendable {
    /// Runs `work` after a delay. Injected so tests can move time by hand.
    public typealias Scheduler = (_ delay: TimeInterval, _ work: @escaping () -> Void) -> Void

    public static let serverName = "Demo Mac"
    static let tickInterval: TimeInterval = 1
    static let audioLevelInterval: TimeInterval = 0.1
    static let saveDuration: TimeInterval = 1.2
    static let statusResetDelay: TimeInterval = 2
    static let thumbnailDelay: TimeInterval = 0.2

    public static let connectedState = ConnectionState.connected(
        serverName: serverName,
        serverVersion: "Demo",
        host: "demo",
        port: 0
    )

    private let now: () -> Date
    private let schedule: Scheduler
    private let renderThumbnail: (CompanionClipSummary) -> String?

    private let lock = NSLock()
    private var state: DemoCompanionState?
    /// Bumped on start and stop, so work scheduled for an earlier run is dropped.
    private var runGeneration = 0
    /// Bumped whenever the save status changes, so a stale reset can't clear a newer status.
    private var saveGeneration = 0
    private var isAudioLevelsSubscribed = false
    private var audioLevelPhase = 0.0

    private let stateSubject = CurrentValueSubject<ConnectionState, Never>(.disconnected)
    public var connectionState: AnyPublisher<ConnectionState, Never> {
        stateSubject.eraseToAnyPublisher()
    }
    public var currentConnectionState: ConnectionState {
        stateSubject.value
    }

    private let eventsSubject = PassthroughSubject<CompanionServerEvent, Never>()
    public var events: AnyPublisher<CompanionServerEvent, Never> {
        eventsSubject.eraseToAnyPublisher()
    }

    /// The fake Mac's state while the demo runs.
    public var currentState: DemoCompanionState? {
        lock.lock()
        defer { lock.unlock() }
        return state
    }

    public init(
        now: @escaping () -> Date = Date.init,
        schedule: @escaping Scheduler = { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        },
        renderThumbnail: @escaping (CompanionClipSummary) -> String? = DemoThumbnailRenderer.render
    ) {
        self.now = now
        self.schedule = schedule
        self.renderThumbnail = renderThumbnail
    }

    // MARK: - Lifecycle

    public func start() {
        lock.lock()
        guard state == nil else {
            lock.unlock()
            return
        }
        let initial = DemoCompanionState.initial(now: nowSeconds)
        state = initial
        runGeneration += 1
        let generation = runGeneration
        lock.unlock()

        stateSubject.send(Self.connectedState)
        eventsSubject.send(.snapshot(initial.snapshot))
        scheduleTick(generation)
    }

    public func stop() {
        lock.lock()
        state = nil
        isAudioLevelsSubscribed = false
        runGeneration += 1
        lock.unlock()
        stateSubject.send(.disconnected)
    }

    private var nowSeconds: Double {
        now().timeIntervalSince1970
    }

    // MARK: - CompanionLink

    public func resync() -> Bool {
        guard let current = currentState else { return false }
        eventsSubject.send(.snapshot(current.snapshot))
        return true
    }

    public func sendAction(_ actionName: String) -> Bool {
        let at = nowSeconds
        switch actionName {
        case CompanionActions.saveReplay:
            return save { $0.saveReplay() }
        case CompanionActions.takeScreenshot:
            var created: CompanionClipSummary?
            let sent = update { created = $0.takeScreenshot(now: at) }
            if sent, let created {
                eventsSubject.send(.actionFeedback(CompanionActionFeedbackMessage(
                    kind: "success",
                    title: "Screenshot Saved",
                    message: created.filename
                )))
            }
            return sent
        case CompanionActions.saveExtendedReplay:
            return save { $0.saveExtendedReplay() }
        case CompanionActions.toggleBuffer:
            return update { $0.toggleBuffer() }
        case CompanionActions.toggleSession:
            return update { $0.toggleSession(now: at) }
        case CompanionActions.toggleMicrophone:
            return update { $0.toggleMicrophone() }
        case CompanionActions.toggleSystemAudio:
            return update { $0.toggleSystemAudio() }
        case CompanionActions.toggleCamera:
            return update { $0.toggleCamera() }
        case CompanionActions.toggleCursor:
            return update { $0.toggleCursor() }
        case CompanionActions.toggleAutoRecordGames:
            return update { $0.toggleAutoRecordGames() }
        default:
            return false
        }
    }

    public func saveReplayDuration(_ durationSeconds: Int) -> Bool {
        save { $0.saveReplay(durationSeconds: durationSeconds) }
    }

    public func getThumbnail(_ clipId: String) -> Bool {
        lock.lock()
        let running = state != nil
        let clip = state?.clips.first { $0.id == clipId }
        let generation = runGeneration
        lock.unlock()
        guard running else { return false }

        // Answered later, as the Mac would, and never from inside the request.
        // An unknown clip gets an empty answer, so the request doesn't stay pending.
        schedule(Self.thumbnailDelay) { [weak self] in
            guard let self, self.isCurrentRun(generation) else { return }
            self.eventsSubject.send(.thumbnail(clipId: clipId, base64: clip.flatMap(self.renderThumbnail)))
        }
        return true
    }

    public func revealClip(_ clipId: String) -> Bool {
        update { $0.revealClip(clipId) }
    }

    public func deleteClip(_ clipId: String) -> Bool {
        update { $0.deleteClip(clipId) }
    }

    public func trimClip(_ clipId: String) -> Bool {
        let at = nowSeconds
        return update { $0.trimClip(clipId, now: at) }
    }

    public func copyClip(_ clipId: String) -> Bool {
        update { $0.copyClip(clipId) }
    }

    public func setVolume(target: String, volume: Double, maxGain: Double? = nil) -> Bool {
        update { $0.setVolume(target: target, volume: volume, maxGain: maxGain) }
    }

    public func toggleAppMute(_ bundleId: String) -> Bool {
        update { $0.toggleAppMute(bundleId) }
    }

    public func unmuteAllApps() -> Bool {
        update { $0.unmuteAllApps() }
    }

    public func selectDisplay(_ displayId: String) -> Bool {
        update { $0.selectDisplay(displayId) }
    }

    public func applyProfile(_ profileId: String) -> Bool {
        update { $0.applyProfile(profileId) }
    }

    public func subscribeAudioLevels() -> Bool {
        lock.lock()
        guard state != nil else {
            lock.unlock()
            return false
        }
        let alreadySubscribed = isAudioLevelsSubscribed
        isAudioLevelsSubscribed = true
        let generation = runGeneration
        lock.unlock()

        if !alreadySubscribed {
            scheduleAudioLevelsTick(generation)
        }
        return true
    }

    public func unsubscribeAudioLevels() -> Bool {
        lock.lock()
        let wasRunning = state != nil
        isAudioLevelsSubscribed = false
        lock.unlock()
        return wasRunning
    }

    public func toggleClipFavorite(_ clipId: String) -> Bool {
        update { $0.toggleClipFavorite(clipId) }
    }

    public func updateClipMetadata(clipId: String, isFavorite: Bool?, tags: [String]?, note: String?) -> Bool {
        update { $0.updateClipMetadata(clipId: clipId, isFavorite: isFavorite, tags: tags, note: note) }
    }

    public func renameClip(clipId: String, newName: String) -> Bool {
        update { $0.renameClip(clipId: clipId, newName: newName) }
    }

    public func setCameraLayout(position: String?, size: String?) -> Bool {
        update { $0.setCameraLayout(position: position, size: size) }
    }

    public func pushToMute(active: Bool) -> Bool {
        update { $0.pushToMute(active: active) }
    }

    public func requestClipMedia(_ clipId: String) -> Bool {
        lock.lock()
        let running = state != nil
        let generation = runGeneration
        lock.unlock()
        guard running else { return false }

        schedule(Self.thumbnailDelay) { [weak self] in
            guard let self, self.isCurrentRun(generation) else { return }
            self.eventsSubject.send(.clipMedia(CompanionClipMediaResponse(
                clipId: clipId,
                error: "Video streaming requires a live connection to ReplayCap on your Mac."
            )))
        }
        return true
    }

    /// Switches the demo Mac's atmosphere, as changing Appearance on a real Mac would.
    @discardableResult
    public func selectAtmosphere(_ atmosphereId: String) -> Bool {
        update { $0.selectAtmosphere(atmosphereId) }
    }

    // MARK: - State changes

    /// Applies a change and sends the new state if the phone would see it.
    /// False when the demo isn't running.
    @discardableResult
    private func update(_ change: (inout DemoCompanionState) -> Void) -> Bool {
        lock.lock()
        guard var current = state else {
            lock.unlock()
            return false
        }
        let before = current
        change(&current)
        state = current
        lock.unlock()

        let snapshot = current.snapshot
        if snapshot != before.snapshot {
            eventsSubject.send(.stateChanged(snapshot))
        }
        return true
    }

    /// Starts a save, then plays it out: "saving", the new clip with "saved", back to "idle".
    private func save(_ request: (inout DemoCompanionState) -> Void) -> Bool {
        var status: String?
        let sent = update {
            let before = $0.saveStatus
            request(&$0)
            if $0.saveStatus != before { status = $0.saveStatus }
        }
        guard let status else { return sent }

        let generation = bumpSaveGeneration()
        if status == "saving" {
            scheduleSaveStep(after: Self.saveDuration, generation: generation) { [weak self] in
                guard let self else { return }
                let at = self.nowSeconds
                self.update { $0.finishSave(now: at) }
                self.scheduleStatusReset()
            }
        } else {
            scheduleStatusReset(generation: generation)
        }
        return sent
    }

    private func scheduleStatusReset(generation: Int? = nil) {
        let generation = generation ?? bumpSaveGeneration()
        scheduleSaveStep(after: Self.statusResetDelay, generation: generation) { [weak self] in
            self?.update { $0.resetSaveStatus() }
        }
    }

    private func scheduleSaveStep(after delay: TimeInterval, generation: Int, _ work: @escaping () -> Void) {
        lock.lock()
        let run = runGeneration
        lock.unlock()
        schedule(delay) { [weak self] in
            guard let self, self.isCurrentRun(run), self.isCurrentSave(generation) else { return }
            work()
        }
    }

    private func bumpSaveGeneration() -> Int {
        lock.lock()
        defer { lock.unlock() }
        saveGeneration += 1
        return saveGeneration
    }

    private func isCurrentSave(_ generation: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return saveGeneration == generation
    }

    private func isCurrentRun(_ generation: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return runGeneration == generation && state != nil
    }

    private func scheduleTick(_ generation: Int) {
        schedule(Self.tickInterval) { [weak self] in
            guard let self, self.isCurrentRun(generation) else { return }
            self.update { $0.tick(seconds: Self.tickInterval) }
            self.scheduleTick(generation)
        }
    }

    private func scheduleAudioLevelsTick(_ generation: Int) {
        schedule(Self.audioLevelInterval) { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let shouldEmit = (self.runGeneration == generation && self.state != nil && self.isAudioLevelsSubscribed)
            let snapshot = self.state
            self.audioLevelPhase += 0.35
            let phase = self.audioLevelPhase
            self.lock.unlock()
            guard shouldEmit, let state = snapshot else { return }

            let micRaw = (state.isMicrophoneEnabled && !state.isMicrophoneMuted)
                ? min(1.0, max(0.05, (0.38 + 0.28 * sin(phase) + 0.14 * cos(phase * 2.3)) * min(state.microphoneVolume, 2.0)))
                : 0.0
            let sysRaw = (state.isSystemAudioEnabled && !state.isSystemAudioMuted)
                ? min(1.0, max(0.05, (0.45 + 0.25 * cos(phase * 0.9) + 0.12 * sin(phase * 1.7)) * state.systemAudioVolume))
                : 0.0

            self.eventsSubject.send(.audioLevels(CompanionAudioLevelsMessage(
                microphone: micRaw,
                systemAudio: sysRaw
            )))
            self.scheduleAudioLevelsTick(generation)
        }
    }
}
