import Foundation

/// Parses ReplayCap QR pairing URIs of the form:
/// `replaycap://pair?hosts=<comma-separated-IPs>&port=<port>&id=<serverId>&name=<url-encoded-serverName>`
public struct QRPairingURI: Sendable, Equatable {
    public let hosts: [String]
    public let port: Int
    public let serverId: String?
    public let serverName: String?

    public init(hosts: [String], port: Int, serverId: String? = nil, serverName: String? = nil) {
        self.hosts = hosts
        self.port = port
        self.serverId = serverId
        self.serverName = serverName
    }

    public static func parse(_ raw: String, defaultPort: Int = 7375) -> QRPairingURI? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "replaycap",
              components.host?.lowercased() == "pair",
              let queryItems = components.queryItems else {
            return nil
        }

        let queryMap: [String: String] = Dictionary(
            queryItems.compactMap { item in
                guard let value = item.value else { return nil }
                return (item.name.lowercased(), value)
            },
            uniquingKeysWith: { first, _ in first }
        )

        guard let hostsRaw = queryMap["hosts"] else { return nil }
        let hosts = hostsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !hosts.isEmpty else { return nil }

        let port: Int
        if let portRaw = queryMap["port"], !portRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let parsed = Int(portRaw.trimmingCharacters(in: .whitespacesAndNewlines)),
                  (1...65535).contains(parsed) else {
                return nil
            }
            port = parsed
        } else {
            port = defaultPort
        }

        let serverId = queryMap["id"].flatMap { val -> String? in
            let s = val.trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? nil : s
        }

        let serverName = queryMap["name"].flatMap { val -> String? in
            let s = val.trimmingCharacters(in: .whitespacesAndNewlines)
            return s.isEmpty ? nil : s
        }

        return QRPairingURI(hosts: hosts, port: port, serverId: serverId, serverName: serverName)
    }
}
