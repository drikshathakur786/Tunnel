import Combine
import Foundation
import TunnelKit

#if canImport(FamilyControls) && canImport(ManagedSettings)
import FamilyControls
import ManagedSettings
#endif

@MainActor
final class TunnelScreenTimeManager: ObservableObject {
    @Published private(set) var isAuthorized = false
    @Published private(set) var shieldedCount: Int = TunnelSharedState.loadShieldedAppCount()
    @Published var isPickerPresented = false
    @Published var statusNote: String?

    #if canImport(FamilyControls) && canImport(ManagedSettings)
    @Published var activitySelection = FamilyActivitySelection()
    private let store = ManagedSettingsStore()
    #endif

    init() {
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
        if let saved = TunnelSharedState.loadShieldSelectionData(),
           let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self, from: saved) {
            activitySelection = decoded
            shieldedCount = decoded.applicationTokens.count + decoded.webDomainTokens.count + decoded.categoryTokens.count
        }
        #endif
    }

    func requestAuthorizationAndPresentPicker() async {
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
            if isAuthorized {
                isPickerPresented = true
                statusNote = nil
            } else {
                statusNote = "Screen Time access denied in Settings."
            }
        } catch {
            isAuthorized = false
            statusNote = "Family Controls capability requires physical device + Apple Developer provisioning."
        }
        #else
        statusNote = "Screen Time shielding requires iOS physical device."
        #endif
    }

    func applyShieldSelection() {
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        let apps = activitySelection.applicationTokens
        let domains = activitySelection.webDomainTokens
        let categories = activitySelection.categoryTokens

        store.shield.applications = apps.isEmpty ? nil : apps
        store.shield.webDomains = domains.isEmpty ? nil : domains
        store.shield.applicationCategories = categories.isEmpty ? nil : .specific(categories)

        let total = apps.count + domains.count + categories.count
        shieldedCount = total
        let encoded = try? JSONEncoder().encode(activitySelection)
        TunnelSharedState.saveShieldSelectionData(encoded, appCount: total)
        statusNote = total > 0 ? "Shield armed for \(total) native targets." : "Native app shield cleared."
        #endif
    }

    func clearAllShields() {
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        activitySelection = FamilyActivitySelection()
        store.clearAllSettings()
        shieldedCount = 0
        TunnelSharedState.saveShieldSelectionData(nil, appCount: 0)
        statusNote = "Native app shield cleared."
        #endif
    }
}
