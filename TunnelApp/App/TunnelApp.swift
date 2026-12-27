import SwiftData
import SwiftUI
import TunnelKit

@main
struct TunnelApp: App {
    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
        .modelContainer(TunnelModelContainer.shared)
    }
}
