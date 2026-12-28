import Foundation
import Security

public enum TunnelAuthMode: String, Codable, Equatable, Sendable {
    case supabase
    case local
}

public struct TunnelAuthSession: Codable, Equatable, Sendable {
    public let userID: String
    public let email: String
    public var displayName: String
    public let accessToken: String
    public let refreshToken: String?
    public let mode: TunnelAuthMode
    public let createdAt: Date

    public init(
        userID: String,
        email: String,
        displayName: String,
        accessToken: String,
        refreshToken: String? = nil,
        mode: TunnelAuthMode,
        createdAt: Date = Date()
    ) {
        self.userID = userID
        self.email = email
        self.displayName = displayName
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.mode = mode
        self.createdAt = createdAt
    }

    public var initials: String {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ").filter { !$0.isEmpty }
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        if let first = parts.first, first.count >= 2 {
            return String(first.prefix(2)).uppercased()
        }
        let emailPrefix = email.split(separator: "@").first ?? Substring(trimmed)
        return String(emailPrefix.prefix(2)).uppercased().isEmpty ? "TN" : String(emailPrefix.prefix(2)).uppercased()
    }
}

public enum TunnelKeychainStore {
    public static let defaultService = "com.driksha.tunnel.auth"
    private static let sessionAccount = "activeSession.v1"

    public static func save<T: Encodable>(_ value: T, service: String = defaultService, account: String) throws {
        let data = try JSONEncoder().encode(value)
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        if status == errSecMissingEntitlement {
            UserDefaults.standard.set(data, forKey: fallbackKey(service: service, account: account))
            return
        }
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    public static func load<T: Decodable>(_ type: T.Type, service: String = defaultService, account: String) -> T? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            return try? JSONDecoder().decode(T.self, from: data)
        }
        if status == errSecMissingEntitlement,
           let fallbackData = UserDefaults.standard.data(forKey: fallbackKey(service: service, account: account)) {
            return try? JSONDecoder().decode(T.self, from: fallbackData)
        }
        return nil
    }

    public static func delete(service: String = defaultService, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: fallbackKey(service: service, account: account))
    }

    private static func fallbackKey(service: String, account: String) -> String {
        "tunnel.keychainFallback.\(service).\(account)"
    }

    public static func saveSession(_ session: TunnelAuthSession, service: String = defaultService) throws {
        try save(session, service: service, account: sessionAccount)
    }

    public static func loadSession(service: String = defaultService) -> TunnelAuthSession? {
        load(TunnelAuthSession.self, service: service, account: sessionAccount)
    }

    public static func clearSession(service: String = defaultService) {
        delete(service: service, account: sessionAccount)
    }
}
