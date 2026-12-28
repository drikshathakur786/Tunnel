import CryptoKit
import Foundation

public enum TunnelAuthError: LocalizedError, Equatable, Sendable {
    case invalidName
    case invalidEmail
    case weakPassword
    case passwordMismatch
    case invalidCredentials
    case accountAlreadyExists
    case emailConfirmationRequired
    case networkFailure(String)

    public var errorDescription: String? {
        switch self {
        case .invalidName:
            return "Enter your display name."
        case .invalidEmail:
            return "Enter a valid email address."
        case .weakPassword:
            return "Password must be at least 6 characters."
        case .passwordMismatch:
            return "Passwords do not match."
        case .invalidCredentials:
            return "Incorrect email or password."
        case .accountAlreadyExists:
            return "An account with this email already exists."
        case .emailConfirmationRequired:
            return "Check your inbox to confirm your email, then sign in."
        case .networkFailure(let message):
            return message
        }
    }
}

public actor TunnelAuthService {
    public static let shared = TunnelAuthService()

    private let urlSession: URLSession
    private let keychainService: String
    private let defaultsSuiteName: String?
    private let cloudConfigProvider: @Sendable () -> (url: URL, anonKey: String)?

    private struct LocalStoredCredential: Codable {
        let userID: String
        let email: String
        let displayName: String
        let salt: String
        let passwordHash: String
        let createdAt: Date
    }

    private static let localUsersDefaultsKey = "tunnel.localAuthUsers.v1"

    public init(
        keychainService: String = "com.driksha.tunnel.auth",
        defaultsSuiteName: String? = nil,
        cloudConfigProvider: (@Sendable () -> (url: URL, anonKey: String)?)? = nil
    ) {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        self.urlSession = URLSession(configuration: config)
        self.keychainService = keychainService
        self.defaultsSuiteName = defaultsSuiteName
        self.cloudConfigProvider = cloudConfigProvider ?? {
            guard let url = AppSecrets.supabaseURL,
                  let key = AppSecrets.supabaseAnonKey else {
                return nil
            }
            return (url, key)
        }
    }

    public func currentSession() -> TunnelAuthSession? {
        TunnelKeychainStore.loadSession(service: keychainService)
    }

    public func signIn(email rawEmail: String, password: String) async throws -> TunnelAuthSession {
        let email = Self.normalizeEmail(rawEmail)
        guard Self.isValidEmail(email) else { throw TunnelAuthError.invalidEmail }
        guard password.count >= 6 else { throw TunnelAuthError.weakPassword }

        if let cloud = cloudConfigProvider() {
            let session = try await signInSupabase(email: email, password: password, url: cloud.url, anonKey: cloud.anonKey)
            try TunnelKeychainStore.saveSession(session, service: keychainService)
            return session
        }

        let users = loadLocalUsers()
        guard let stored = users[email],
              Self.hashPassword(password, salt: stored.salt) == stored.passwordHash else {
            throw TunnelAuthError.invalidCredentials
        }

        let session = TunnelAuthSession(
            userID: stored.userID,
            email: stored.email,
            displayName: stored.displayName,
            accessToken: "local_\(UUID().uuidString)",
            mode: .local
        )
        try TunnelKeychainStore.saveSession(session, service: keychainService)
        return session
    }

    public func signUp(
        displayName rawName: String,
        email rawEmail: String,
        password: String,
        confirmPassword: String
    ) async throws -> TunnelAuthSession {
        let displayName = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let email = Self.normalizeEmail(rawEmail)

        guard !displayName.isEmpty else { throw TunnelAuthError.invalidName }
        guard Self.isValidEmail(email) else { throw TunnelAuthError.invalidEmail }
        guard password.count >= 6 else { throw TunnelAuthError.weakPassword }
        guard password == confirmPassword else { throw TunnelAuthError.passwordMismatch }

        if let cloud = cloudConfigProvider() {
            let session = try await signUpSupabase(
                displayName: displayName,
                email: email,
                password: password,
                url: cloud.url,
                anonKey: cloud.anonKey
            )
            try TunnelKeychainStore.saveSession(session, service: keychainService)
            return session
        }

        var users = loadLocalUsers()
        guard users[email] == nil else {
            throw TunnelAuthError.accountAlreadyExists
        }

        let salt = UUID().uuidString
        let record = LocalStoredCredential(
            userID: UUID().uuidString,
            email: email,
            displayName: displayName,
            salt: salt,
            passwordHash: Self.hashPassword(password, salt: salt),
            createdAt: Date()
        )
        users[email] = record
        saveLocalUsers(users)

        let session = TunnelAuthSession(
            userID: record.userID,
            email: record.email,
            displayName: record.displayName,
            accessToken: "local_\(UUID().uuidString)",
            mode: .local
        )
        try TunnelKeychainStore.saveSession(session, service: keychainService)
        return session
    }

    public func updateDisplayName(_ rawName: String) throws -> TunnelAuthSession? {
        let cleaned = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { throw TunnelAuthError.invalidName }
        guard var current = TunnelKeychainStore.loadSession(service: keychainService) else {
            return nil
        }

        current.displayName = cleaned
        try TunnelKeychainStore.saveSession(current, service: keychainService)

        if current.mode == .local {
            var users = loadLocalUsers()
            if let existing = users[current.email] {
                users[current.email] = LocalStoredCredential(
                    userID: existing.userID,
                    email: existing.email,
                    displayName: cleaned,
                    salt: existing.salt,
                    passwordHash: existing.passwordHash,
                    createdAt: existing.createdAt
                )
                saveLocalUsers(users)
            }
        }
        return current
    }

    public func signOut() async {
        if let current = TunnelKeychainStore.loadSession(service: keychainService),
           current.mode == .supabase,
           let cloud = cloudConfigProvider() {
            var req = URLRequest(url: cloud.url.appendingPathComponent("auth/v1/logout"))
            req.httpMethod = "POST"
            req.setValue(cloud.anonKey, forHTTPHeaderField: "apikey")
            req.setValue("Bearer \(current.accessToken)", forHTTPHeaderField: "Authorization")
            _ = try? await urlSession.data(for: req)
        }
        TunnelKeychainStore.clearSession(service: keychainService)
    }

    // MARK: - Supabase Auth REST
    private func signInSupabase(
        email: String,
        password: String,
        url: URL,
        anonKey: String
    ) async throws -> TunnelAuthSession {
        var components = URLComponents(url: url.appendingPathComponent("auth/v1/token"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "grant_type", value: "password")]

        var req = URLRequest(url: components.url!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "email": email,
            "password": password
        ])

        let (data, response) = try await urlSession.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw TunnelAuthError.networkFailure("Unable to reach authentication server.")
        }
        if !(200...299).contains(http.statusCode) {
            throw TunnelAuthError.networkFailure(Self.extractErrorMessage(from: data) ?? "Invalid email or password.")
        }
        return try Self.parseSupabaseSession(from: data, fallbackEmail: email, fallbackName: nil)
    }

    private func signUpSupabase(
        displayName: String,
        email: String,
        password: String,
        url: URL,
        anonKey: String
    ) async throws -> TunnelAuthSession {
        var req = URLRequest(url: url.appendingPathComponent("auth/v1/signup"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(anonKey, forHTTPHeaderField: "apikey")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "email": email,
            "password": password,
            "data": ["display_name": displayName]
        ])

        let (data, response) = try await urlSession.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw TunnelAuthError.networkFailure("Unable to reach authentication server.")
        }
        if !(200...299).contains(http.statusCode) {
            throw TunnelAuthError.networkFailure(Self.extractErrorMessage(from: data) ?? "Sign up failed.")
        }

        if let session = try? Self.parseSupabaseSession(from: data, fallbackEmail: email, fallbackName: displayName) {
            return session
        }
        throw TunnelAuthError.emailConfirmationRequired
    }

    private static func parseSupabaseSession(
        from data: Data,
        fallbackEmail: String,
        fallbackName: String?
    ) throws -> TunnelAuthSession {
        struct AuthPayload: Decodable {
            struct User: Decodable {
                let id: String
                let email: String?
                let user_metadata: [String: String]?
            }
            let access_token: String?
            let refresh_token: String?
            let user: User?
        }

        let decoded = try JSONDecoder().decode(AuthPayload.self, from: data)
        guard let token = decoded.access_token, !token.isEmpty else {
            throw TunnelAuthError.emailConfirmationRequired
        }
        let email = decoded.user?.email ?? fallbackEmail
        let metadataName = decoded.user?.user_metadata?["display_name"]
        let defaultName = email.split(separator: "@").first.map(String.init) ?? "Operator"
        return TunnelAuthSession(
            userID: decoded.user?.id ?? UUID().uuidString,
            email: email,
            displayName: fallbackName ?? metadataName ?? defaultName,
            accessToken: token,
            refreshToken: decoded.refresh_token,
            mode: .supabase
        )
    }

    private static func extractErrorMessage(from data: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return (json["msg"] as? String)
            ?? (json["error_description"] as? String)
            ?? (json["message"] as? String)
    }

    // MARK: - Local Device Auth Helpers
    private func defaults() -> UserDefaults {
        TunnelSharedState.defaults(suiteName: defaultsSuiteName)
    }

    private func loadLocalUsers() -> [String: LocalStoredCredential] {
        guard let data = defaults().data(forKey: Self.localUsersDefaultsKey),
              let decoded = try? JSONDecoder().decode([String: LocalStoredCredential].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func saveLocalUsers(_ users: [String: LocalStoredCredential]) {
        if let encoded = try? JSONEncoder().encode(users) {
            defaults().set(encoded, forKey: Self.localUsersDefaultsKey)
        }
    }

    private static func normalizeEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public static func isValidEmail(_ email: String) -> Bool {
        let trimmed = normalizeEmail(email)
        let parts = trimmed.split(separator: "@")
        guard parts.count == 2, !parts[0].isEmpty else { return false }
        let domainParts = parts[1].split(separator: ".")
        return domainParts.count >= 2 && domainParts.allSatisfy { !$0.isEmpty }
    }

    private static func hashPassword(_ password: String, salt: String) -> String {
        let input = Data("\(salt)::\(password)".utf8)
        let digest = SHA256.hash(data: input)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
