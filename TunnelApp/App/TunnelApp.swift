import SwiftData
import SwiftUI
import TunnelKit

@main
struct TunnelApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
                .onOpenURL { url in
                    if let request = TunnelSharedState.parseDeepLink(url) {
                        TunnelSharedState.saveHandoff(request)
                        NotificationCenter.default.post(name: .tunnelHandoffRequested, object: nil)
                    }
                }
        }
        .modelContainer(TunnelModelContainer.shared)
    }
}
