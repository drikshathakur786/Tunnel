import SwiftUI
import TunnelKit

struct RootTabView: View {
    @AppStorage("tunnel.hasCompletedOnboarding.v1") private var hasCompletedOnboarding = false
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

            floatingCapsuleTabBar
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .sheet(isPresented: $authViewModel.isAuthPresented) {
            AuthView(viewModel: authViewModel)
        }
        .fullScreenCover(isPresented: $authViewModel.isProfilePresented) {
            ProfileView(viewModel: authViewModel)
        }
        .fullScreenCover(isPresented: onboardingBinding) {
            OnboardingFlowView {
                hasCompletedOnboarding = true
            }
        }
    }

    private var onboardingBinding: Binding<Bool> {
        Binding(
            get: { !hasCompletedOnboarding },
            set: { shouldShow in
                if !shouldShow {
                    hasCompletedOnboarding = true
                }
            }
        )
    }

    private var floatingCapsuleTabBar: some View {
        HStack(spacing: 4) {
            ForEach(TunnelTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.88)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        Text(tab.rawValue)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(isSelected ? TunnelTheme.inkPrimary : Color.clear)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(TunnelTheme.surface)
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
        )
    }
}

#Preview {
    RootTabView()
        .modelContainer(TunnelModelContainer.shared)
}
