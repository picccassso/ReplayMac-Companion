import Foundation
import UIKit

public enum OneShotCommandError: LocalizedError, Sendable, Equatable {
    case noRememberedMac
    case noReachableEndpoint
    case connectionFailed(String)
    case pairingRequired(String)
    case timedOut

    public var errorDescription: String? {
        switch self {
        case .noRememberedMac:
            return "No paired Mac found. Open ReplayCap Companion and connect to your Mac first."
        case .noReachableEndpoint:
            return "Could not find a network address for your paired Mac."
        case .connectionFailed(let msg):
            return msg
        case .pairingRequired(let serverName):
            return "“\(serverName)” needs approval in ReplayCap. Open the app to pair."
        case .timedOut:
            return "Timed out waiting for ReplayCap on your Mac."
        }
    }
}

/// Executes a single authenticated WebSocket action against the last paired Mac
/// without launching the UI (used by iOS App Intents / Shortcuts / Action Button).
public struct OneShotCommandRunner: Sendable {
    private let defaults: UserDefaults
    private let secretStore: PairingSecretStoring
    private let timeoutSeconds: TimeInterval

    public init(
        defaults: UserDefaults = .standard,
        secretStore: PairingSecretStoring = KeychainPairingSecretStore(),
        timeoutSeconds: TimeInterval = 5.0
    ) {
        self.defaults = defaults
        self.secretStore = secretStore
        self.timeoutSeconds = timeoutSeconds
    }

    public func sendAction(_ actionName: String) async throws -> String {
        let store = RememberedMacStore(defaults: defaults)
        guard let mac = store.loadLatest() else {
            throw OneShotCommandError.noRememberedMac
        }

        let endpoints = Self.endpoints(for: mac)
        guard !endpoints.isEmpty else {
            throw OneShotCommandError.noReachableEndpoint
        }

        let deviceId = DeviceIdentity.loadOrCreate()
        let rawName = await MainActor.run { UIDevice.current.name.trimmingCharacters(in: .whitespacesAndNewlines) }
        let deviceName = rawName.isEmpty ? "iOS Device" : rawName

        var lastError: Error = OneShotCommandError.timedOut
        for endpoint in endpoints {
            do {
                return try await execute(
                    actionName: actionName,
                    endpoint: endpoint,
                    deviceId: deviceId,
                    deviceName: deviceName
                )
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    static func endpoints(for mac: RememberedMac) -> [MacEndpoint] {
        var list: [MacEndpoint] = []
        if mac.lastUsedUsb, let usbPort = mac.usbPort {
            list.append(MacEndpoint(host: MacEndpoint.usbHost, port: usbPort))
        }
        if let network = mac.networkEndpoint {
            list.append(network)
        }
        if !mac.lastUsedUsb, let usbPort = mac.usbPort {
            list.append(MacEndpoint(host: MacEndpoint.usbHost, port: usbPort))
        }
        return list
    }

    private func execute(
        actionName: String,
        endpoint: MacEndpoint,
        deviceId: String,
        deviceName: String
    ) async throws -> String {
        let cleanHost = endpoint.host.trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: "%").first ?? endpoint.host
        let formattedHost = (cleanHost.contains(":") && !cleanHost.hasPrefix("[")) ? "[\(cleanHost)]" : cleanHost
        guard let url = URL(string: "ws://\(formattedHost):\(endpoint.port)") else {
            throw OneShotCommandError.connectionFailed("Invalid Mac host address.")
        }

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        let session = URLSession(configuration: config)
        let task = session.webSocketTask(with: url)
        task.resume()

        defer {
            task.cancel(with: .normalClosure, reason: nil)
            session.invalidateAndCancel()
        }

        return try await withThrowingTaskGroup(of: String.self) { group in
            group.addTask {
                let hello = try CompanionProtocolParser.encodeClientMessage(.hello(deviceId: deviceId, deviceName: deviceName))
                try await task.send(.string(hello))

                var approvedServerName = "your Mac"
                var challengeServerId: String? = nil
                var sentAction = false

                while !Task.isCancelled {
                    let message = try await task.receive()
                    let text: String
                    switch message {
                    case .string(let s): text = s
                    case .data(let d): text = String(decoding: d, as: UTF8.self)
                    @unknown default: text = ""
                    }

                    switch CompanionProtocolParser.parse(text) {
                    case .challenge(let challenge):
                        challengeServerId = challenge.serverId
                        let proof = secretStore.secret(forServerId: challenge.serverId).map {
                            PairingProof.make(secret: $0, serverId: challenge.serverId, deviceId: deviceId, nonce: challenge.nonce)
                        }
                        let reply = try CompanionProtocolParser.encodeClientMessage(.authProof(proof))
                        try await task.send(.string(reply))

                    case .auth(let auth):
                        switch auth.status.lowercased() {
                        case "approved":
                            approvedServerName = auth.serverName
                            if let sId = auth.serverId ?? challengeServerId,
                               let encoded = auth.pairingSecret,
                               let secret = Data(base64Encoded: encoded) {
                                secretStore.save(secret, forServerId: sId)
                            }
                            if !sentAction {
                                sentAction = true
                                let cmd = try CompanionProtocolParser.encodeClientMessage(.action(actionName))
                                try await task.send(.string(cmd))
                            }
                        case "pending":
                            throw OneShotCommandError.pairingRequired(auth.serverName)
                        case "denied":
                            throw OneShotCommandError.pairingRequired(auth.serverName)
                        default:
                            break
                        }

                    case .snapshot:
                        if !sentAction {
                            sentAction = true
                            let cmd = try CompanionProtocolParser.encodeClientMessage(.action(actionName))
                            try await task.send(.string(cmd))
                        }

                    case .stateChanged, .actionFeedback:
                        if sentAction {
                            return approvedServerName
                        }

                    case .serverError(let err):
                        throw OneShotCommandError.connectionFailed(err.message)

                    default:
                        break
                    }
                }
                throw OneShotCommandError.timedOut
            }

            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
                throw OneShotCommandError.timedOut
            }

            let result = try await group.next()!
            group.cancelAll()
            return result
        }
    }
}
