import Combine
import Foundation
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

    private let authService: TunnelAuthService
    private static let defaultWindowKey = "tunnel.pref.defaultWindow.v1"
    private static let strictModeKey = "tunnel.pref.strictMode.v1"

    init(authService: TunnelAuthService = .shared) {
        self.authService = authService
        let savedMinutes = UserDefaults.standard.integer(forKey: Self.defaultWindowKey)
        self.defaultWindow = TunnelDurationPreset(rawValue: savedMinutes) ?? .twentyFiveMinutes
        self.strictModePreferred = UserDefaults.standard.bool(forKey: Self.strictModeKey)

        Task { [weak self] in
            guard let self else { return }
            self.session = await authService.currentSession()
        }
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
        await authService.signOut()
        session = nil
        clearSensitiveFields()
        isProfilePresented = false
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
