import Foundation
import Combine

/// What the repository drives: ReplayCap over the socket, or the in-memory
/// demo Mac. Each command returns whether it was sent.
public protocol CompanionLink: AnyObject {
    var events: AnyPublisher<CompanionServerEvent, Never> { get }

    func resync() -> Bool
    func sendAction(_ actionName: String) -> Bool
    func saveReplayDuration(_ durationSeconds: Int) -> Bool
    func getThumbnail(_ clipId: String) -> Bool
    func revealClip(_ clipId: String) -> Bool
    func deleteClip(_ clipId: String) -> Bool
    func trimClip(_ clipId: String) -> Bool
    func copyClip(_ clipId: String) -> Bool
    func setVolume(target: String, volume: Double, maxGain: Double?) -> Bool
    func toggleAppMute(_ bundleId: String) -> Bool
    func unmuteAllApps() -> Bool
    func selectDisplay(_ displayId: String) -> Bool
    func applyProfile(_ profileId: String) -> Bool
    func subscribeAudioLevels() -> Bool
    func unsubscribeAudioLevels() -> Bool
    func toggleClipFavorite(_ clipId: String) -> Bool
    func updateClipMetadata(clipId: String, isFavorite: Bool?, tags: [String]?, note: String?) -> Bool
    func renameClip(clipId: String, newName: String) -> Bool
    func setCameraLayout(position: String?, size: String?) -> Bool
    func pushToMute(active: Bool) -> Bool
    func requestClipMedia(_ clipId: String) -> Bool
}

public extension CompanionLink {
    func setVolume(target: String, volume: Double) -> Bool {
        setVolume(target: target, volume: volume, maxGain: nil)
    }
}

extension CompanionWebSocketClient: CompanionLink {}
