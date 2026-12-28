import Foundation

public struct TunnelHandoffRequest: Codable, Equatable, Sendable {
    public let platformRawValue: String
    public let intent: String
    public let durationMinutes: Int
    public let source: String
    public let createdAt: Date

    public init(
        platformRawValue: String,
        intent: String,
        durationMinutes: Int = 25,
        source: String,
        createdAt: Date = Date()
    ) {
        self.platformRawValue = platformRawValue
        self.intent = intent
        self.durationMinutes = durationMinutes
        self.source = source
        self.createdAt = createdAt
    }

    public var platform: TunnelPlatform {
        TunnelPlatform(rawValue: platformRawValue) ?? .youtube
    }

    public var durationPreset: TunnelDurationPreset {
        switch durationMinutes {
        case ...15:
            return .tenMinutes
        case 35...:
            return .fortyFiveMinutes
        default:
            return .twentyFiveMinutes
        }
    }
}

public struct TunnelActiveSessionSnapshot: Codable, Equatable, Sendable {
    public let platformRawValue: String
    public let declaredIntent: String
    public let startedAt: Date
    public let targetEndDate: Date
    public let blockedCount: Int
    public let isActive: Bool

    public init(
        platformRawValue: String,
        declaredIntent: String,
        startedAt: Date,
        targetEndDate: Date,
        blockedCount: Int,
        isActive: Bool
    ) {
        self.platformRawValue = platformRawValue
        self.declaredIntent = declaredIntent
        self.startedAt = startedAt
        self.targetEndDate = targetEndDate
        self.blockedCount = blockedCount
        self.isActive = isActive
    }
}

public enum TunnelSharedState {
    private static let handoffKey = "tunnel.pendingHandoff.v1"
    private static let activeSessionKey = "tunnel.activeSessionSnapshot.v1"
    private static let shieldSelectionKey = "tunnel.shieldSelectionData.v1"
    private static let shieldedAppCountKey = "tunnel.shieldedAppCount.v1"

    public static func defaults(suiteName: String? = AppSecrets.appGroupID) -> UserDefaults {
        if let suiteName, let shared = UserDefaults(suiteName: suiteName) {
            return shared
        }
        return .standard
    }

    public static func saveHandoff(
        _ request: TunnelHandoffRequest,
        defaults: UserDefaults = defaults()
    ) {
        if let data = try? JSONEncoder().encode(request) {
            defaults.set(data, forKey: handoffKey)
        }
    }

    public static func consumeHandoff(
        defaults: UserDefaults = defaults()
    ) -> TunnelHandoffRequest? {
        guard let data = defaults.data(forKey: handoffKey),
              let request = try? JSONDecoder().decode(TunnelHandoffRequest.self, from: data) else {
            return nil
        }
        defaults.removeObject(forKey: handoffKey)
        return request
    }

    public static func saveActiveSession(
        _ snapshot: TunnelActiveSessionSnapshot,
        defaults: UserDefaults = defaults()
    ) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: activeSessionKey)
        }
    }

    public static func loadActiveSession(
        defaults: UserDefaults = defaults()
    ) -> TunnelActiveSessionSnapshot? {
        guard let data = defaults.data(forKey: activeSessionKey),
              let snapshot = try? JSONDecoder().decode(TunnelActiveSessionSnapshot.self, from: data) else {
            return nil
        }
        return snapshot
    }

    public static func clearActiveSession(
        defaults: UserDefaults = defaults()
    ) {
        defaults.removeObject(forKey: activeSessionKey)
    }

    public static func saveShieldSelectionData(
        _ data: Data?,
        appCount: Int,
        defaults: UserDefaults = defaults()
    ) {
        if let data {
            defaults.set(data, forKey: shieldSelectionKey)
        } else {
            defaults.removeObject(forKey: shieldSelectionKey)
        }
        defaults.set(max(0, appCount), forKey: shieldedAppCountKey)
    }

    public static func loadShieldSelectionData(
        defaults: UserDefaults = defaults()
    ) -> Data? {
        defaults.data(forKey: shieldSelectionKey)
    }

    public static func loadShieldedAppCount(
        defaults: UserDefaults = defaults()
    ) -> Int {
        defaults.integer(forKey: shieldedAppCountKey)
    }

    /// Parses deep links such as `tunnel://open?platform=youtube&intent=Swift%20Actors&duration=25`.
    public static func parseDeepLink(_ url: URL) -> TunnelHandoffRequest? {
        guard url.scheme?.lowercased() == "tunnel" else {
            return nil
        }

        let host = (url.host ?? "").lowercased()
        let path = url.path.lowercased()
        guard host == "open" || path == "/open" || host.isEmpty else {
            return nil
        }

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = components?.queryItems ?? []
        let lookup = Dictionary(uniqueKeysWithValues: items.compactMap { item -> (String, String)? in
            guard let value = item.value else { return nil }
            return (item.name.lowercased(), value)
        })

        let rawPlatform = (lookup["platform"] ?? "youtube").lowercased()
        let platform = TunnelPlatform(rawValue: rawPlatform) ?? .youtube
        let intent = (lookup["intent"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let minutes = Int(lookup["duration"] ?? "") ?? 25

        return TunnelHandoffRequest(
            platformRawValue: platform.rawValue,
            intent: intent,
            durationMinutes: minutes,
            source: "deeplink"
        )
    }
}
