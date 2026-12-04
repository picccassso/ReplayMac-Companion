import Foundation
import AppIntents

@available(iOS 16.0, *)
public struct SaveReplayIntent: AppIntent {
    public static let title: LocalizedStringResource = "Save Replay"
    public static let description = IntentDescription("Saves the current ReplayCap replay buffer on your computer.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let serverName = try await OneShotCommandRunner().sendAction(CompanionActions.saveReplay)
        return .result(dialog: "Saved replay on \(serverName).")
    }
}

@available(iOS 16.0, *)
public struct TakeScreenshotIntent: AppIntent {
    public static let title: LocalizedStringResource = "Take Screenshot"
    public static let description = IntentDescription("Captures a screenshot of the current screen on your computer with ReplayCap.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let serverName = try await OneShotCommandRunner().sendAction(CompanionActions.takeScreenshot)
        return .result(dialog: "Took screenshot on \(serverName).")
    }
}

@available(iOS 16.0, *)
public struct ToggleMicMuteIntent: AppIntent {
    public static let title: LocalizedStringResource = "Toggle Microphone Mute"
    public static let description = IntentDescription("Mutes or unmutes your microphone in ReplayCap on your computer.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let serverName = try await OneShotCommandRunner().sendAction(CompanionActions.toggleMicrophone)
        return .result(dialog: "Toggled microphone on \(serverName).")
    }
}

@available(iOS 16.0, *)
public struct ToggleBufferIntent: AppIntent {
    public static let title: LocalizedStringResource = "Toggle Replay Buffer"
    public static let description = IntentDescription("Starts or stops the ReplayCap replay buffer on your computer.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let serverName = try await OneShotCommandRunner().sendAction(CompanionActions.toggleBuffer)
        return .result(dialog: "Toggled replay buffer on \(serverName).")
    }
}

@available(iOS 16.0, *)
public struct ToggleSessionIntent: AppIntent {
    public static let title: LocalizedStringResource = "Toggle Session Recording"
    public static let description = IntentDescription("Starts or stops a full ReplayCap session recording on your computer.")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let serverName = try await OneShotCommandRunner().sendAction(CompanionActions.toggleSession)
        return .result(dialog: "Toggled session recording on \(serverName).")
    }
}

@available(iOS 16.0, *)
public struct ReplayCapAppShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: SaveReplayIntent(),
            phrases: [
                "Save replay in \(.applicationName)",
                "Save last replay with \(.applicationName)"
            ],
            shortTitle: "Save Replay",
            systemImageName: "arrow.down.to.line.compact"
        )
        AppShortcut(
            intent: TakeScreenshotIntent(),
            phrases: [
                "Take screenshot in \(.applicationName)",
                "Capture screenshot with \(.applicationName)"
            ],
            shortTitle: "Take Screenshot",
            systemImageName: "camera.viewfinder"
        )
        AppShortcut(
            intent: ToggleMicMuteIntent(),
            phrases: [
                "Toggle mic mute in \(.applicationName)",
                "Mute microphone in \(.applicationName)"
            ],
            shortTitle: "Toggle Mic Mute",
            systemImageName: "mic.slash.fill"
        )
        AppShortcut(
            intent: ToggleBufferIntent(),
            phrases: [
                "Toggle replay buffer in \(.applicationName)"
            ],
            shortTitle: "Toggle Buffer",
            systemImageName: "play.circle.fill"
        )
        AppShortcut(
            intent: ToggleSessionIntent(),
            phrases: [
                "Toggle session recording in \(.applicationName)"
            ],
            shortTitle: "Toggle Session",
            systemImageName: "record.circle"
        )
    }
}
