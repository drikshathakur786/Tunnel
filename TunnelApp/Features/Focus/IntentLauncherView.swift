import SwiftData
import SwiftUI
import TunnelKit

struct IntentLauncherView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    @StateObject private var viewModel = TunnelSessionViewModel()
    @ObservedObject var authViewModel: TunnelAuthViewModel
    @FocusState private var intentFieldFocused: Bool

    @State private var launchHapticTrigger = false
    @State private var isRecentExpanded = false

    var body: some View {
        VStack(spacing: 0) {
            topHeaderRow
                .padding(.horizontal, 18)
                .padding(.top, 12)

            Spacer(minLength: 16)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    Spacer(minLength: 32)
                    controlConsoleCard
                    primaryLaunchButton
                    recentSessionsCard
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 96)
            }
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .fullScreenCover(isPresented: $viewModel.isBrowserPresented) {
            TunnelBrowserView(viewModel: viewModel, authViewModel: authViewModel)
        }
        .onReceive(NotificationCenter.default.publisher(for: .tunnelHandoffRequested)) { _ in
            processPendingHandoff()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                processPendingHandoff()
            }
        }
        .onAppear {
            if !authViewModel.isSignedIn {
                viewModel.durationPreset = authViewModel.defaultWindow
            }
            viewModel.strictModeEnabled = authViewModel.strictModePreferred
            processPendingHandoff()
        }
        .onChange(of: authViewModel.defaultWindow) { _, newWindow in
            if !viewModel.isBrowserPresented {
                viewModel.durationPreset = newWindow
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: launchHapticTrigger)
    }

    // MARK: - Top Header (Focus + • READY + Profile Pill)
    private var topHeaderRow: some View {
        HStack(alignment: .center) {
            Text("Focus")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(TunnelTheme.aligned)
                        .frame(width: 6, height: 6)
                    Text("READY")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(TunnelTheme.aligned)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(TunnelTheme.alignedTint.opacity(0.65))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(TunnelTheme.aligned.opacity(0.35), lineWidth: TunnelTheme.hairlineWidth)
                )

                Button {
                    authViewModel.openAccountEntry()
                } label: {
                    Group {
                        if authViewModel.isSignedIn {
                            Text(authViewModel.operatorInitials)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.inkPrimary)
                        } else {
                            Image(systemName: "person")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(TunnelTheme.inkSecondary)
                        }
                    }
                    .frame(width: 30, height: 30)
                    .background(TunnelTheme.surface)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(authViewModel.isSignedIn ? "Open profile" : "Sign in or create account")
            }
        }
    }

    // MARK: - Unified Control Console Card (DOMAIN / INTENT / WINDOW)
    private var controlConsoleCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            // DOMAIN
            VStack(alignment: .leading, spacing: 10) {
                Text("DOMAIN")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                HStack(spacing: 4) {
                    ForEach(TunnelPlatform.allCases) { platform in
                        let selected = viewModel.selectedPlatform == platform
                        Button {
                            viewModel.selectedPlatform = platform
                        } label: {
                            Text(shortPlatformLabel(platform))
                                .font(.subheadline.weight(selected ? .semibold : .medium))
                                .foregroundStyle(selected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(selected ? TunnelTheme.inkPrimary : Color.clear)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .background(TunnelTheme.surfaceRecessed)
                .clipShape(Capsule())
            }
            .padding(16)

            Divider()
                .overlay(TunnelTheme.hairline)

            // INTENT
            VStack(alignment: .leading, spacing: 10) {
                Text("INTENT")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                TextField(intentExampleHint, text: $viewModel.declaredIntent)
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .focused($intentFieldFocused)
                    .submitLabel(.go)
                    .onSubmit {
                        triggerSessionStart()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(TunnelTheme.surfaceRecessed)
                    .clipShape(Capsule())
            }
            .padding(16)

            Divider()
                .overlay(TunnelTheme.hairline)

            // WINDOW + STRICT LOCK
            VStack(spacing: 12) {
                HStack {
                    Text("WINDOW")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.9)
                        .foregroundStyle(TunnelTheme.inkTertiary)

                    Spacer()

                    HStack(spacing: 4) {
                        ForEach(TunnelDurationPreset.allCases) { preset in
                            let selected = viewModel.durationPreset == preset
                            Button {
                                viewModel.durationPreset = preset
                            } label: {
                                Text(preset.label)
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(selected ? TunnelTheme.inkPrimary : TunnelTheme.inkSecondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(selected ? TunnelTheme.surface : Color.clear)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule()
                                            .stroke(selected ? TunnelTheme.signal : Color.clear, lineWidth: 1.2)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(TunnelTheme.surfaceRecessed)
                    .clipShape(Capsule())
                }

                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.strictModeEnabled ? "lock.fill" : "lock")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(viewModel.strictModeEnabled ? TunnelTheme.signal : TunnelTheme.inkTertiary)
                        Text("STRICT BUDDY KEY")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(viewModel.strictModeEnabled ? TunnelTheme.inkPrimary : TunnelTheme.inkTertiary)
                    }

                    Spacer()

                    Button {
                        viewModel.strictModeEnabled.toggle()
                    } label: {
                        Text(viewModel.strictModeEnabled ? "ARMED" : "OFF")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .tracking(0.7)
                            .foregroundStyle(viewModel.strictModeEnabled ? TunnelTheme.signal : TunnelTheme.inkSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(viewModel.strictModeEnabled ? TunnelTheme.signalTint.opacity(0.65) : TunnelTheme.surfaceRecessed)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(viewModel.strictModeEnabled ? TunnelTheme.signal.opacity(0.5) : Color.clear, lineWidth: 0.85)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .tunnelHairlineCard(cornerRadius: 18, background: TunnelTheme.surface)
    }

    // MARK: - Primary Launch CTA
    private var primaryLaunchButton: some View {
        Button {
            triggerSessionStart()
        } label: {
            HStack(spacing: 8) {
                Text("Open \(shortPlatformLabel(viewModel.selectedPlatform))")
                    .font(.subheadline.weight(.semibold))
                Image(systemName: "arrow.right")
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(viewModel.canStartSession ? TunnelTheme.signal : TunnelTheme.inkTertiary.opacity(0.35))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.canStartSession)
    }

    // MARK: - Collapsible Recent Sessions
    @ViewBuilder
    private var recentSessionsCard: some View {
        if !sessions.isEmpty {
            VStack(spacing: 0) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isRecentExpanded.toggle()
                    }
                } label: {
                    HStack {
                        Text("Recent Sessions")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(TunnelTheme.inkPrimary)

                        Spacer()

                        Text("\(sessions.count)")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(TunnelTheme.inkTertiary)

                        Image(systemName: isRecentExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 15)
                }
                .buttonStyle(.plain)

                if isRecentExpanded {
                    Divider()
                        .overlay(TunnelTheme.hairline)

                    ForEach(Array(sessions.prefix(4).enumerated()), id: \.element.id) { index, session in
                        HStack(spacing: 12) {
                            Text(session.declaredIntent)
                                .font(TunnelTypography.bodyMedium)
                                .foregroundStyle(TunnelTheme.inkPrimary)
                                .lineLimit(1)

                            Spacer()

                            Text("\(session.plannedDurationSeconds / 60)m • \(session.driftWarningsCount) CUT")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(TunnelTheme.inkTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if index < min(3, sessions.count - 1) {
                            Divider()
                                .overlay(TunnelTheme.hairline)
                                .padding(.leading, 16)
                        }
                    }
                }
            }
            .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
        }
    }

    private func shortPlatformLabel(_ platform: TunnelPlatform) -> String {
        platform == .instagram ? "IG" : platform.displayName
    }

    private var intentExampleHint: String {
        switch viewModel.selectedPlatform {
        case .youtube: return "Learning Swift Concurrency actors"
        case .instagram: return "Reply to client DM"
        case .reddit: return "WKWebView cache solutions"
        case .x: return "WWDC SwiftData threads"
        }
    }

    private func triggerSessionStart() {
        guard viewModel.canStartSession else { return }
        intentFieldFocused = false
        launchHapticTrigger.toggle()
        viewModel.startSession(in: modelContext)
    }

    private func processPendingHandoff() {
        guard let request = TunnelSharedState.consumeHandoff() else { return }
        viewModel.applyHandoff(request, in: modelContext)
    }
}
