import Combine
import Foundation
import SwiftData
import TunnelKit

enum TunnelAuthScreenMode: String, CaseIterable, Identifiable {
    case signIn = "Sign In"
    case signUp = "Create Account"

    var id: String { rawValue }
}

@MainActor
final class TunnelAuthViewModel: ObservableObject {
    @Published private(set) var session: TunnelAuthSession?
    @Published var isAuthPresented = false
    @Published var isProfilePresented = false

    @Published var authMode: TunnelAuthScreenMode = .signIn
    @Published var displayName: String = ""
    @Published var email: String = ""
    @Published var password: String = ""
    @Published var confirmPassword: String = ""
    @Published private(set) var isSubmitting = false
    @Published var errorMessage: String?
    @Published var infoMessage: String?

    @Published var defaultWindow: TunnelDurationPreset {
        didSet {
            UserDefaults.standard.set(defaultWindow.rawValue, forKey: Self.defaultWindowKey)
        }
    }

    @Published var strictModePreferred: Bool {
        didSet {
            UserDefaults.standard.set(strictModePreferred, forKey: Self.strictModeKey)
        }
    }

    @Published var buddyEmail: String {
        didSet {
            UserDefaults.standard.set(buddyEmail, forKey: Self.buddyEmailKey)
        }
    }

    @Published private(set) var incomingBuddyRequests: [TunnelBuddyKeyRequestDTO] = []
    @Published private(set) var isSyncing = false
    @Published private(set) var syncStatusLabel: String?

    private let authService: TunnelAuthService
    private let buddyService: TunnelBuddyKeyService
    private var realtimeTask: Task<Void, Never>?

    private static let defaultWindowKey = "tunnel.pref.defaultWindow.v1"
    private static let strictModeKey = "tunnel.pref.strictMode.v1"
    private static let buddyEmailKey = "tunnel.pref.buddyEmail.v1"

    init(
        authService: TunnelAuthService = .shared,
        buddyService: TunnelBuddyKeyService = .shared
    ) {
        self.authService = authService
        self.buddyService = buddyService
        let savedMinutes = UserDefaults.standard.integer(forKey: Self.defaultWindowKey)
        self.defaultWindow = TunnelDurationPreset(rawValue: savedMinutes) ?? .twentyFiveMinutes
        self.strictModePreferred = UserDefaults.standard.bool(forKey: Self.strictModeKey)
        self.buddyEmail = UserDefaults.standard.string(forKey: Self.buddyEmailKey) ?? ""

        Task { [weak self] in
            guard let self else { return }
            self.session = await authService.currentSession()
            await self.refreshIncomingBuddyRequests()
            self.startRealtimeListenerIfNeeded()
        }
    }

    deinit {
        realtimeTask?.cancel()
    }

    var isSignedIn: Bool {
        session != nil
    }

    var isAIKeyConfigured: Bool {
        AppSecrets.llmAPIKey != nil
    }

    var isCloudConfigured: Bool {
        AppSecrets.isCloudConfigured
    }

    var operatorInitials: String {
        session?.initials ?? "TN"
    }

    func openAccountEntry() {
        clearFeedback()
        if isSignedIn {
            isProfilePresented = true
        } else {
            isAuthPresented = true
        }
    }

    func openProfile() {
        clearFeedback()
        isProfilePresented = true
    }

    func switchMode(_ mode: TunnelAuthScreenMode) {
        authMode = mode
        clearFeedback()
    }

    func submit() async {
        clearFeedback()
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            switch authMode {
            case .signIn:
                let signedIn = try await authService.signIn(email: email, password: password)
                session = signedIn
                clearSensitiveFields()
                isAuthPresented = false
                await refreshIncomingBuddyRequests()
                startRealtimeListenerIfNeeded()

            case .signUp:
                let created = try await authService.signUp(
                    displayName: displayName,
                    email: email,
                    password: password,
                    confirmPassword: confirmPassword
                )
                session = created
                clearSensitiveFields()
                isAuthPresented = false
                await refreshIncomingBuddyRequests()
                startRealtimeListenerIfNeeded()
            }
        } catch let authError as TunnelAuthError {
            if authError == .emailConfirmationRequired {
                infoMessage = authError.errorDescription
                authMode = .signIn
                password = ""
                confirmPassword = ""
            } else {
                errorMessage = authError.errorDescription
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func updateName(_ newName: String) async {
        clearFeedback()
        do {
            if let updated = try await authService.updateDisplayName(newName) {
                session = updated
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func signOut() async {
        realtimeTask?.cancel()
        realtimeTask = nil
        await authService.signOut()
        session = nil
        incomingBuddyRequests = []
        clearSensitiveFields()
        isProfilePresented = false
    }

    func syncCloudData(in modelContext: ModelContext) async {
        guard let session, session.mode == .supabase else {
            syncStatusLabel = "Local Keychain mode"
            return
        }
        isSyncing = true
        let pulled = await TunnelCloudSyncService.shared.pullFromCloud(into: modelContext, session: session)
        await refreshIncomingBuddyRequests()
        isSyncing = false
        syncStatusLabel = pulled > 0 ? "Synced \(pulled) items" : "Up to date"
    }

    func refreshIncomingBuddyRequests() async {
        let lookupEmail = session?.email ?? ""
        guard !lookupEmail.isEmpty else {
            incomingBuddyRequests = []
            return
        }
        incomingBuddyRequests = await buddyService.fetchIncomingRequests(forEmail: lookupEmail, session: session)
    }

    func respondToBuddyRequest(_ request: TunnelBuddyKeyRequestDTO, approve: Bool) async {
        await buddyService.respondToRequest(id: request.id, approve: approve, session: session)
        await refreshIncomingBuddyRequests()
    }

    private func startRealtimeListenerIfNeeded() {
        realtimeTask?.cancel()
        guard let session, session.mode == .supabase else { return }

        realtimeTask = Task { [weak self] in
            let stream = await TunnelSupabaseClient.shared.subscribeBuddyRequests(accessToken: session.accessToken)
            for await _ in stream {
                guard !Task.isCancelled, let self else { break }
                await self.refreshIncomingBuddyRequests()
            }
        }
    }

    private func clearFeedback() {
        errorMessage = nil
        infoMessage = nil
    }

    private func clearSensitiveFields() {
        password = ""
        confirmPassword = ""
    }
}
