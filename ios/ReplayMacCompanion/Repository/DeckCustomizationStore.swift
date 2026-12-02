import Foundation

public enum DeckTileId: String, Codable, Sendable, CaseIterable, Identifiable {
    case saveReplay
    case takeScreenshot
    case saveExtendedReplay
    case replayBuffer
    case session
    case microphone
    case systemAudio
    case camera
    case pushToMute

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .saveReplay: return "Save Replay"
        case .takeScreenshot: return "Take Screenshot"
        case .saveExtendedReplay: return "Save Extended Replay"
        case .replayBuffer: return "Start / Stop Buffer"
        case .session: return "Session Recording"
        case .microphone: return "Microphone"
        case .systemAudio: return "System Audio"
        case .camera: return "Camera Overlay"
        case .pushToMute: return "Push-to-Mute Pad"
        }
    }

    public var systemImage: String {
        switch self {
        case .saveReplay: return "arrow.down.to.line.compact"
        case .takeScreenshot: return "camera.viewfinder"
        case .saveExtendedReplay: return "clock.arrow.circlepath"
        case .replayBuffer: return "play.fill"
        case .session: return "record.circle"
        case .microphone: return "mic.fill"
        case .systemAudio: return "speaker.wave.2.fill"
        case .camera: return "video.fill"
        case .pushToMute: return "mic.slash.circle.fill"
        }
    }
}

public struct DeckConfiguration: Codable, Sendable, Equatable {
    public var orderedTiles: [DeckTileId]
    public var hiddenTiles: Set<DeckTileId>
    public var volumeButtonSaveEnabled: Bool

    public static let `default` = DeckConfiguration(
        orderedTiles: DeckTileId.allCases,
        hiddenTiles: [],
        volumeButtonSaveEnabled: false
    )

    public init(
        orderedTiles: [DeckTileId] = DeckTileId.allCases,
        hiddenTiles: Set<DeckTileId> = [],
        volumeButtonSaveEnabled: Bool = false
    ) {
        // Ensure any newly added enum cases are appended without duplicates.
        var seen = Set<DeckTileId>()
        var normalized: [DeckTileId] = []
        for tile in orderedTiles where seen.insert(tile).inserted {
            normalized.append(tile)
        }
        for tile in DeckTileId.allCases where seen.insert(tile).inserted {
            normalized.append(tile)
        }
        self.orderedTiles = normalized
        self.hiddenTiles = hiddenTiles
        self.volumeButtonSaveEnabled = volumeButtonSaveEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case orderedTiles
        case hiddenTiles
        case volumeButtonSaveEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let orderedTiles = try container.decodeIfPresent([DeckTileId].self, forKey: .orderedTiles) ?? DeckTileId.allCases
        let hiddenTiles = try container.decodeIfPresent(Set<DeckTileId>.self, forKey: .hiddenTiles) ?? []
        let volumeButtonSaveEnabled = try container.decodeIfPresent(Bool.self, forKey: .volumeButtonSaveEnabled) ?? false
        self.init(
            orderedTiles: orderedTiles,
            hiddenTiles: hiddenTiles,
            volumeButtonSaveEnabled: volumeButtonSaveEnabled
        )
    }

    public func isVisible(_ tile: DeckTileId) -> Bool {
        !hiddenTiles.contains(tile)
    }

    public mutating func setVisible(_ tile: DeckTileId, visible: Bool) {
        if visible {
            hiddenTiles.remove(tile)
        } else {
            hiddenTiles.insert(tile)
        }
    }
}

public final class DeckCustomizationStore: @unchecked Sendable {
    private static let storageKey = "deck_mode_configuration_v1"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> DeckConfiguration {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode(DeckConfiguration.self, from: data) else {
            return .default
        }
        return DeckConfiguration(
            orderedTiles: decoded.orderedTiles,
            hiddenTiles: decoded.hiddenTiles,
            volumeButtonSaveEnabled: decoded.volumeButtonSaveEnabled
        )
    }

    public func save(_ config: DeckConfiguration) {
        guard let data = try? JSONEncoder().encode(config) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    public func reset() {
        defaults.removeObject(forKey: Self.storageKey)
    }
}
