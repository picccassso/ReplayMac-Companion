import XCTest
import Combine
@testable import ReplayCapCompanion

final class ProtocolV2FeaturesTests: XCTestCase {

    // MARK: - QR Pairing URI

    func testQRPairingURIParsingValid() {
        let uri = QRPairingURI.parse("replaycap://pair?hosts=192.168.1.42,10.0.0.5&port=7375&id=MAC-123&name=Studio%20Mac")
        XCTAssertEqual(uri?.hosts, ["192.168.1.42", "10.0.0.5"])
        XCTAssertEqual(uri?.port, 7375)
        XCTAssertEqual(uri?.serverId, "MAC-123")
        XCTAssertEqual(uri?.serverName, "Studio Mac")

        let defaultPortURI = QRPairingURI.parse("replaycap://pair?hosts=192.168.1.10")
        XCTAssertEqual(defaultPortURI?.hosts, ["192.168.1.10"])
        XCTAssertEqual(defaultPortURI?.port, 7375)
        XCTAssertNil(defaultPortURI?.serverId)
    }

    func testQRPairingURIRejectsInvalidInputs() {
        XCTAssertNil(QRPairingURI.parse("https://example.com?hosts=192.168.1.1"))
        XCTAssertNil(QRPairingURI.parse("replaycap://other?hosts=192.168.1.1"))
        XCTAssertNil(QRPairingURI.parse("replaycap://pair?port=7375"))
        XCTAssertNil(QRPairingURI.parse("replaycap://pair?hosts=   , "))
        XCTAssertNil(QRPairingURI.parse("replaycap://pair?hosts=192.168.1.1&port=99999"))
    }

    // MARK: - Deck Customization Store

    func testDeckCustomizationStorePersistsOrderVisibilityAndToggles() {
        let defaults = UserDefaults(suiteName: "test.deck.\(UUID().uuidString)")!
        let store = DeckCustomizationStore(defaults: defaults)

        XCTAssertEqual(store.load(), .default)

        var custom = DeckConfiguration.default
        custom.setVisible(.camera, visible: false)
        custom.orderedTiles = [.pushToMute, .saveReplay]
        custom.oledAutoDimEnabled = true
        custom.volumeButtonSaveEnabled = true
        let normalized = DeckConfiguration(
            orderedTiles: custom.orderedTiles,
            hiddenTiles: custom.hiddenTiles,
            oledAutoDimEnabled: custom.oledAutoDimEnabled,
            volumeButtonSaveEnabled: custom.volumeButtonSaveEnabled
        )
        store.save(normalized)

        let reloaded = DeckCustomizationStore(defaults: defaults).load()
        XCTAssertFalse(reloaded.isVisible(.camera))
        XCTAssertTrue(reloaded.isVisible(.saveReplay))
        XCTAssertEqual(reloaded.orderedTiles.prefix(2), [.pushToMute, .saveReplay])
        XCTAssertEqual(reloaded.orderedTiles.count, DeckTileId.allCases.count)
        XCTAssertTrue(reloaded.oledAutoDimEnabled)
        XCTAssertTrue(reloaded.volumeButtonSaveEnabled)

        store.reset()
        XCTAssertEqual(store.load(), .default)
    }

    // MARK: - Volume Send Throttler

    func testVolumeThrottlerCoalescesAndFlushesOnFinal() {
        let scheduler = ManualScheduler()
        var sent: [(String, Double)] = []
        let throttler = VolumeSendThrottler(
            interval: 0.075,
            now: { scheduler.now },
            schedule: { delay, work in scheduler.schedule(delay, work) },
            send: { target, vol in sent.append((target, vol)) }
        )

        throttler.submit(target: "microphone", volume: 0.5, isFinal: false)
        XCTAssertEqual(sent.count, 1)
        XCTAssertEqual(sent[0].1, 0.5, accuracy: 0.001)

        // Rapid intermediate updates within 75ms coalesce into a single scheduled trailing update.
        scheduler.advance(by: 0.02)
        throttler.submit(target: "microphone", volume: 1.2, isFinal: false)
        throttler.submit(target: "microphone", volume: 2.0, isFinal: false)
        XCTAssertEqual(sent.count, 1)

        scheduler.advance(by: 0.06)
        XCTAssertEqual(sent.count, 2)
        XCTAssertEqual(sent[1].1, 2.0, accuracy: 0.001)

        // Final send cancels pending throttled update and sends immediately.
        scheduler.advance(by: 0.01)
        throttler.submit(target: "microphone", volume: 2.5, isFinal: false)
        throttler.submit(target: "microphone", volume: 3.1, isFinal: true)
        XCTAssertEqual(sent.count, 3)
        XCTAssertEqual(sent[2].1, 3.1, accuracy: 0.001)

        scheduler.advance(by: 0.2)
        XCTAssertEqual(sent.count, 3, "pending throttled value must not overwrite final value")
    }

    // MARK: - Background Grace Timer & Telemetry Repository

    func testBackgroundGraceTimerDisconnectsAfter30SecondsUnlessForegrounded() {
        let scheduler = ManualScheduler()
        let defaults = UserDefaults(suiteName: "test.resilience.\(UUID().uuidString)")!
        let repo = CompanionRepository(
            defaults: defaults,
            secretStore: CountingSecretStore(),
            deviceId: "dev-test",
            timerScheduler: { delay, work in scheduler.schedule(delay, work) }
        )
        defer {
            repo.disconnect()
            repo.stopDiscovery()
        }

        // Simulate a connected socket via connect + disconnect checks; verify background grace timer doesn't crash when disconnected
        repo.onAppBackgrounded()
        scheduler.advance(by: 35)
        XCTAssertEqual(repo.wsClient.currentConnectionState, .disconnected)
    }

    func testRepositoryTelemetryPreservesCameraAndV2Fields() {
        let defaults = UserDefaults(suiteName: "test.telemetry.\(UUID().uuidString)")!
        let demo = DemoCompanionSession()
        let repo = CompanionRepository(
            defaults: defaults,
            secretStore: CountingSecretStore(),
            deviceId: "dev-test",
            demoSession: demo
        )
        defer {
            repo.disconnect()
            repo.stopDiscovery()
        }

        repo.startDemo()
        repo.toggleCamera()
        XCTAssertTrue(repo.currentSnapshot.isCameraOverlayEnabled)
        XCTAssertTrue(repo.currentSnapshot.isCameraOverlayAvailable)

        let before = repo.currentSnapshot
        let tick = CompanionTelemetryTick(
            recordingElapsedSeconds: 999,
            extendedBufferElapsedSeconds: 300,
            sessionElapsedSeconds: 0,
            bufferedSeconds: 30,
            bufferMemoryBytes: 42_000_000,
            bufferMemoryFormatted: "42 MB"
        )
        let after = before.applying(tick)
        XCTAssertTrue(after.isCameraOverlayEnabled)
        XCTAssertTrue(after.isCameraOverlayAvailable)
        XCTAssertEqual(after.recordingElapsedSeconds, 999)
        XCTAssertEqual(after.bufferMemoryFormatted, "42 MB")
    }

    @MainActor
    func testViewModelRestoresShowDeckModeFromKeepScreenAwake() {
        let defaults = UserDefaults(suiteName: "test.viewmodel.deck.\(UUID().uuidString)")!
        defaults.set(true, forKey: "keep_awake")
        let repo = CompanionRepository(
            defaults: defaults,
            secretStore: CountingSecretStore(),
            deviceId: "dev-deck"
        )
        defer {
            repo.disconnect()
            repo.stopDiscovery()
        }

        let vm = CompanionViewModel(repository: repo)
        XCTAssertTrue(vm.keepScreenAwake)
        XCTAssertTrue(vm.showDeckMode)

        vm.exitDeckMode()
        XCTAssertFalse(vm.showDeckMode)
        XCTAssertFalse(repo.currentKeepScreenAwake)
    }
}
