import SwiftUI
import TunnelKit

struct RootTabView: View {
    @State private var selectedTab: TunnelTab = .focus

    var body: some View {
        TabView(selection: $selectedTab) {
            ForEach(TunnelTab.allCases) { tab in
                tabContent(for: tab)
                    .tabItem {
                        Label(tab.rawValue, systemImage: tab.systemImage)
                    }
                    .tag(tab)
            }
        }
        .tint(TunnelTheme.signal)
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    @ViewBuilder
    private func tabContent(for tab: TunnelTab) -> some View {
        switch tab {
        case .focus:
            FocusPlaceholderView()
        case .notes:
            NotesPlaceholderView()
        case .patterns:
            PatternsPlaceholderView()
        }
    }
}

#Preview {
    RootTabView()
        .modelContainer(TunnelModelContainer.shared)
}
