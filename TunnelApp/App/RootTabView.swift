import SwiftUI
import TunnelKit

struct RootTabView: View {
    @State private var selectedTab: TunnelTab = .focus
    @StateObject private var authViewModel = TunnelAuthViewModel()

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case .focus:
                    IntentLauncherView(authViewModel: authViewModel)
                case .notes:
                    NotesView()
                case .patterns:
                    PatternsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            floatingGlassTabBar
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $authViewModel.isAuthPresented) {
            AuthView(viewModel: authViewModel)
        }
        .sheet(isPresented: $authViewModel.isProfilePresented) {
            ProfileView(viewModel: authViewModel)
        }
    }

    private var floatingGlassTabBar: some View {
        HStack(spacing: 4) {
            ForEach(TunnelTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 15, weight: isSelected ? .semibold : .regular))
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSelected ? TunnelTheme.inkPrimary : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .tunnelGlass(cornerRadius: 28)
    }
}

#Preview {
    RootTabView()
        .modelContainer(TunnelModelContainer.shared)
}
