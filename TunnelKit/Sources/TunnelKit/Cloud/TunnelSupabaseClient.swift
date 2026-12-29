import Foundation

public struct TunnelSessionSyncDTO: Codable, Equatable, Sendable {
    public let id: UUID
    public let user_id: String
    public let platform: String
    public let declared_intent: String
    public let planned_duration_seconds: Int
    public let elapsed_seconds: Int
    public let drift_warnings_count: Int
    public let strict_mode_enabled: Bool
    public let started_at: Date
    public let ended_at: Date?

    public init(
        id: UUID,
        user_id: String,
        platform: String,
        declared_intent: String,
        planned_duration_seconds: Int,
        elapsed_seconds: Int,
        drift_warnings_count: Int,
        strict_mode_enabled: Bool,
        started_at: Date,
        ended_at: Date?
    ) {
        self.id = id
        self.user_id = user_id
        self.platform = platform
        self.declared_intent = declared_intent
        self.planned_duration_seconds = planned_duration_seconds
        self.elapsed_seconds = elapsed_seconds
        self.drift_warnings_count = drift_warnings_count
        self.strict_mode_enabled = strict_mode_enabled
        self.started_at = started_at
        self.ended_at = ended_at
    }
}

public struct TunnelStudyNoteSyncDTO: Codable, Equatable, Sendable {
    public let id: UUID
    public let user_id: String
    public let session_id: UUID?
    public let source_title: String
    public let source_url: String
    public let takeaways_markdown: String
    public let flashcards_json: String
    public let created_at: Date

    public init(
        id: UUID,
        user_id: String,
        session_id: UUID?,
        source_title: String,
        source_url: String,
        takeaways_markdown: String,
        flashcards_json: String,
        created_at: Date
    ) {
        self.id = id
        self.user_id = user_id
        self.session_id = session_id
        self.source_title = source_title
        self.source_url = source_url
        self.takeaways_markdown = takeaways_markdown
        self.flashcards_json = flashcards_json
        self.created_at = created_at
    }
}

public struct TunnelBuddyKeyRequestDTO: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let requester_id: String
    public let requester_email: String
    public let buddy_email: String
    public let approval_code: String
    public let reason: String
    public let status: String
    public let expires_at: Date
    public let created_at: Date

    public init(
        id: UUID = UUID(),
        requester_id: String,
        requester_email: String,
        buddy_email: String,
        approval_code: String,
        reason: String,
        status: String = "pending",
        expires_at: Date,
        created_at: Date = Date()
    ) {
        self.id = id
        self.requester_id = requester_id
        self.requester_email = requester_email
        self.buddy_email = buddy_email
        self.approval_code = approval_code
        self.reason = reason
        self.status = status
        self.expires_at = expires_at
        self.created_at = created_at
    }
}

public enum TunnelSupabaseError: LocalizedError, Equatable, Sendable {
    case notConfigured
    case unauthorized
    case httpError(Int, String)
    case decodingFailed

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Supabase credentials are not configured in Secrets.xcconfig."
        case .unauthorized:
            return "Sign in with a cloud account to sync."
        case .httpError(let code, let message):
            return "Sync error (\(code)): \(message)"
        case .decodingFailed:
            return "Unexpected response from Supabase."
        }
    }
}

/// Lightweight pure-Swift Supabase REST & Realtime client using URLSession + URLSessionWebSocketTask.
public actor TunnelSupabaseClient {
    public static let shared = TunnelSupabaseClient()

    private let urlSession: URLSession
    private let configProvider: @Sendable () -> (url: URL, anonKey: String)?
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public init(
        urlSession: URLSession? = nil,
        configProvider: (@Sendable () -> (url: URL, anonKey: String)?)? = nil
    ) {
        if let urlSession {
            self.urlSession = urlSession
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 15
            self.urlSession = URLSession(configuration: config)
        }
        self.configProvider = configProvider ?? {
            guard let url = AppSecrets.supabaseURL,
                  let key = AppSecrets.supabaseAnonKey else {
                return nil
            }
            return (url, key)
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            let isoFrac = ISO8601DateFormatter()
            isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = isoFrac.date(from: str) { return d }
            let isoBasic = ISO8601DateFormatter()
            isoBasic.formatOptions = [.withInternetDateTime]
            if let d = isoBasic.date(from: str) { return d }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO8601 date: \(str)")
        }
        self.decoder = dec
    }

    public func isConfigured() -> Bool {
        configProvider() != nil
    }

    // MARK: - Sessions & Notes Sync
    public func upsertSession(_ dto: TunnelSessionSyncDTO, accessToken: String) async throws {
        _ = try await request(
            path: "rest/v1/focus_sessions",
            method: "POST",
            accessToken: accessToken,
            extraHeaders: ["Prefer": "resolution=merge-duplicates"],
            body: try encoder.encode(dto)
        )
    }

    public func fetchSessions(accessToken: String, limit: Int = 50) async throws -> [TunnelSessionSyncDTO] {
        let data = try await request(
            path: "rest/v1/focus_sessions",
            queryItems: [
                URLQueryItem(name: "select", value: "*"),
                URLQueryItem(name: "order", value: "started_at.desc"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ],
            method: "GET",
            accessToken: accessToken
        )
        return try decoder.decode([TunnelSessionSyncDTO].self, from: data)
    }

    public func upsertNote(_ dto: TunnelStudyNoteSyncDTO, accessToken: String) async throws {
        _ = try await request(
            path: "rest/v1/study_notes",
            method: "POST",
            accessToken: accessToken,
            extraHeaders: ["Prefer": "resolution=merge-duplicates"],
            body: try encoder.encode(dto)
        )
    }

    public func fetchNotes(accessToken: String, limit: Int = 50) async throws -> [TunnelStudyNoteSyncDTO] {
        let data = try await request(
            path: "rest/v1/study_notes",
            queryItems: [
                URLQueryItem(name: "select", value: "*"),
                URLQueryItem(name: "order", value: "created_at.desc"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ],
            method: "GET",
            accessToken: accessToken
        )
        return try decoder.decode([TunnelStudyNoteSyncDTO].self, from: data)
    }

    // MARK: - Buddy Key Requests
    public func createBuddyKeyRequest(_ dto: TunnelBuddyKeyRequestDTO, accessToken: String) async throws -> TunnelBuddyKeyRequestDTO {
        let data = try await request(
            path: "rest/v1/buddy_key_requests",
            method: "POST",
            accessToken: accessToken,
            extraHeaders: ["Prefer": "return=representation"],
            body: try encoder.encode(dto)
        )
        let rows = try decoder.decode([TunnelBuddyKeyRequestDTO].self, from: data)
        guard let first = rows.first else { throw TunnelSupabaseError.decodingFailed }
        return first
    }

    public func fetchIncomingBuddyRequests(buddyEmail: String, accessToken: String) async throws -> [TunnelBuddyKeyRequestDTO] {
        let data = try await request(
            path: "rest/v1/buddy_key_requests",
            queryItems: [
                URLQueryItem(name: "select", value: "*"),
                URLQueryItem(name: "buddy_email", value: "ilike.\(buddyEmail.lowercased())"),
                URLQueryItem(name: "status", value: "eq.pending"),
                URLQueryItem(name: "order", value: "created_at.desc")
            ],
            method: "GET",
            accessToken: accessToken
        )
        return try decoder.decode([TunnelBuddyKeyRequestDTO].self, from: data)
    }

    public func fetchBuddyRequest(id: UUID, accessToken: String) async throws -> TunnelBuddyKeyRequestDTO? {
        let data = try await request(
            path: "rest/v1/buddy_key_requests",
            queryItems: [
                URLQueryItem(name: "select", value: "*"),
                URLQueryItem(name: "id", value: "eq.\(id.uuidString.lowercased())")
            ],
            method: "GET",
            accessToken: accessToken
        )
        return try decoder.decode([TunnelBuddyKeyRequestDTO].self, from: data).first
    }

    public func updateBuddyRequestStatus(id: UUID, status: String, accessToken: String) async throws {
        let payload = try JSONSerialization.data(withJSONObject: ["status": status])
        _ = try await request(
            path: "rest/v1/buddy_key_requests",
            queryItems: [
                URLQueryItem(name: "id", value: "eq.\(id.uuidString.lowercased())")
            ],
            method: "PATCH",
            accessToken: accessToken,
            body: payload
        )
    }

    // MARK: - Realtime WebSocket Listener
    /// Subscribes to Supabase Realtime changes on `public.buddy_key_requests`.
    public func subscribeBuddyRequests(accessToken: String) -> AsyncStream<Void> {
        let config = configProvider()
        let session = urlSession

        return AsyncStream { continuation in
            guard let config else {
                continuation.finish()
                return
            }

            var comps = URLComponents(url: config.url.appendingPathComponent("realtime/v1/websocket"), resolvingAgainstBaseURL: false)!
            comps.scheme = config.url.scheme == "http" ? "ws" : "wss"
            comps.queryItems = [
                URLQueryItem(name: "apikey", value: config.anonKey),
                URLQueryItem(name: "vsn", value: "1.0.0")
            ]

            guard let wsURL = comps.url else {
                continuation.finish()
                return
            }

            let socket = session.webSocketTask(with: wsURL)
            socket.resume()

            let readerTask = Task {
                let joinPayload: [String: Any] = [
                    "topic": "realtime:public:buddy_key_requests",
                    "event": "phx_join",
                    "payload": [
                        "config": [
                            "postgres_changes": [
                                [
                                    "event": "*",
                                    "schema": "public",
                                    "table": "buddy_key_requests"
                                ]
                            ]
                        ],
                        "access_token": accessToken
                    ],
                    "ref": "1"
                ]
                if let joinData = try? JSONSerialization.data(withJSONObject: joinPayload),
                   let joinString = String(data: joinData, encoding: .utf8) {
                    try? await socket.send(.string(joinString))
                }

                while !Task.isCancelled {
                    do {
                        let message = try await socket.receive()
                        if case .string(let text) = message,
                           text.contains("postgres_changes") || text.contains("INSERT") || text.contains("UPDATE") {
                            continuation.yield(())
                        }
                    } catch {
                        break
                    }
                }
                socket.cancel(with: .goingAway, reason: nil)
                continuation.finish()
            }

            let heartbeatTask = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 25_000_000_000)
                    guard !Task.isCancelled else { break }
                    let ping: [String: Any] = [
                        "topic": "phoenix",
                        "event": "heartbeat",
                        "payload": [:],
                        "ref": "hb"
                    ]
                    if let data = try? JSONSerialization.data(withJSONObject: ping),
                       let text = String(data: data, encoding: .utf8) {
                        try? await socket.send(.string(text))
                    }
                }
            }

            continuation.onTermination = { _ in
                readerTask.cancel()
                heartbeatTask.cancel()
                socket.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    // MARK: - HTTP Helper
    private func request(
        path: String,
        queryItems: [URLQueryItem] = [],
        method: String,
        accessToken: String,
        extraHeaders: [String: String] = [:],
        body: Data? = nil
    ) async throws -> Data {
        guard let config = configProvider() else {
            throw TunnelSupabaseError.notConfigured
        }

        var components = URLComponents(url: config.url.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }

        var req = URLRequest(url: components.url!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        req.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        for (k, v) in extraHeaders {
            req.setValue(v, forHTTPHeaderField: k)
        }
        req.httpBody = body

        let (data, response) = try await urlSession.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw TunnelSupabaseError.httpError(0, "No HTTP response")
        }
        if http.statusCode == 401 {
            throw TunnelSupabaseError.unauthorized
        }
        guard (200...299).contains(http.statusCode) else {
            let msg = String(data: data, encoding: .utf8) ?? "Request failed"
            throw TunnelSupabaseError.httpError(http.statusCode, msg)
        }
        return data
    }
}
