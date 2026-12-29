import Foundation

public enum TunnelBuddyKeyError: LocalizedError, Equatable, Sendable {
    case invalidBuddyEmail
    case codeMismatch
    case expired
    case missingRequest

    public var errorDescription: String? {
        switch self {
        case .invalidBuddyEmail:
            return "Link a friend's email in Profile before enabling Strict Buddy Key."
        case .codeMismatch:
            return "Incorrect 6-digit Buddy Key."
        case .expired:
            return "This Buddy Key expired. Request a fresh code."
        case .missingRequest:
            return "No active Buddy Key request found."
        }
    }
}

/// Manages 6-digit Strict Mode Buddy Key requests across Supabase Realtime and local offline fallback.
public actor TunnelBuddyKeyService {
    public static let shared = TunnelBuddyKeyService()

    private let supabase: TunnelSupabaseClient
    private let defaultsSuiteName: String?
    private static let localRequestsKey = "tunnel.localBuddyKeyRequests.v1"

    public init(
        supabase: TunnelSupabaseClient = .shared,
        defaultsSuiteName: String? = nil
    ) {
        self.supabase = supabase
        self.defaultsSuiteName = defaultsSuiteName
    }

    public static func generateSixDigitCode() -> String {
        String(format: "%06d", Int.random(in: 100_000...999_999))
    }

    public func requestUnlockCode(
        session: TunnelAuthSession?,
        buddyEmail rawBuddyEmail: String,
        reason: String
    ) async throws -> TunnelBuddyKeyRequestDTO {
        let buddyEmail = rawBuddyEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard TunnelAuthService.isValidEmail(buddyEmail) else {
            throw TunnelBuddyKeyError.invalidBuddyEmail
        }

        let code = Self.generateSixDigitCode()
        let reqDTO = TunnelBuddyKeyRequestDTO(
            requester_id: session?.userID ?? UUID().uuidString,
            requester_email: session?.email ?? "local@tunnel.app",
            buddy_email: buddyEmail,
            approval_code: code,
            reason: reason.trimmingCharacters(in: .whitespacesAndNewlines),
            status: "pending",
            expires_at: Date().addingTimeInterval(300)
        )

        if let session, session.mode == .supabase, await supabase.isConfigured() {
            return try await supabase.createBuddyKeyRequest(reqDTO, accessToken: session.accessToken)
        }

        var local = loadLocalRequests()
        local.insert(reqDTO, at: 0)
        saveLocalRequests(Array(local.prefix(20)))
        return reqDTO
    }

    public func verifyUnlockCode(
        requestID: UUID,
        enteredCode: String,
        session: TunnelAuthSession?
    ) async throws -> Bool {
        let cleanEntered = enteredCode.trimmingCharacters(in: .whitespacesAndNewlines)

        if let session, session.mode == .supabase, await supabase.isConfigured() {
            guard let remote = try await supabase.fetchBuddyRequest(id: requestID, accessToken: session.accessToken) else {
                throw TunnelBuddyKeyError.missingRequest
            }
            guard remote.expires_at > Date() else {
                try? await supabase.updateBuddyRequestStatus(id: requestID, status: "expired", accessToken: session.accessToken)
                throw TunnelBuddyKeyError.expired
            }
            guard remote.approval_code == cleanEntered else {
                throw TunnelBuddyKeyError.codeMismatch
            }
            try await supabase.updateBuddyRequestStatus(id: requestID, status: "approved", accessToken: session.accessToken)
            return true
        }

        var local = loadLocalRequests()
        guard let index = local.firstIndex(where: { $0.id == requestID }) else {
            throw TunnelBuddyKeyError.missingRequest
        }
        let item = local[index]
        guard item.expires_at > Date() else {
            local[index] = updatedStatus(item, status: "expired")
            saveLocalRequests(local)
            throw TunnelBuddyKeyError.expired
        }
        guard item.approval_code == cleanEntered else {
            throw TunnelBuddyKeyError.codeMismatch
        }
        local[index] = updatedStatus(item, status: "approved")
        saveLocalRequests(local)
        return true
    }

    public func fetchIncomingRequests(forEmail email: String, session: TunnelAuthSession?) async -> [TunnelBuddyKeyRequestDTO] {
        let normalized = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else { return [] }

        if let session, session.mode == .supabase, await supabase.isConfigured() {
            return (try? await supabase.fetchIncomingBuddyRequests(buddyEmail: normalized, accessToken: session.accessToken)) ?? []
        }

        return loadLocalRequests().filter {
            $0.status == "pending" && $0.expires_at > Date() && $0.buddy_email.lowercased() == normalized
        }
    }

    public func respondToRequest(id: UUID, approve: Bool, session: TunnelAuthSession?) async {
        let targetStatus = approve ? "approved" : "denied"
        if let session, session.mode == .supabase, await supabase.isConfigured() {
            try? await supabase.updateBuddyRequestStatus(id: id, status: targetStatus, accessToken: session.accessToken)
            return
        }

        var local = loadLocalRequests()
        if let idx = local.firstIndex(where: { $0.id == id }) {
            local[idx] = updatedStatus(local[idx], status: targetStatus)
            saveLocalRequests(local)
        }
    }

    public func checkRequestStatus(id: UUID, session: TunnelAuthSession?) async -> TunnelBuddyKeyRequestDTO? {
        if let session, session.mode == .supabase, await supabase.isConfigured() {
            return try? await supabase.fetchBuddyRequest(id: id, accessToken: session.accessToken)
        }
        return loadLocalRequests().first(where: { $0.id == id })
    }

    private func updatedStatus(_ dto: TunnelBuddyKeyRequestDTO, status: String) -> TunnelBuddyKeyRequestDTO {
        TunnelBuddyKeyRequestDTO(
            id: dto.id,
            requester_id: dto.requester_id,
            requester_email: dto.requester_email,
            buddy_email: dto.buddy_email,
            approval_code: dto.approval_code,
            reason: dto.reason,
            status: status,
            expires_at: dto.expires_at,
            created_at: dto.created_at
        )
    }

    private func defaults() -> UserDefaults {
        TunnelSharedState.defaults(suiteName: defaultsSuiteName)
    }

    private func loadLocalRequests() -> [TunnelBuddyKeyRequestDTO] {
        guard let data = defaults().data(forKey: Self.localRequestsKey),
              let decoded = try? JSONDecoder().decode([TunnelBuddyKeyRequestDTO].self, from: data) else {
            return []
        }
        return decoded
    }

    private func saveLocalRequests(_ list: [TunnelBuddyKeyRequestDTO]) {
        if let encoded = try? JSONEncoder().encode(list) {
            defaults().set(encoded, forKey: Self.localRequestsKey)
        }
    }
}
