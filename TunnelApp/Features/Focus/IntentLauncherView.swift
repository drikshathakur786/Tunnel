import SwiftData
import SwiftUI
import TunnelKit

struct IntentLauncherView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    @StateObject private var viewModel = TunnelSessionViewModel()
    @FocusState private var intentFieldFocused: Bool
    @State private var launchHapticTrigger = false

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    instrumentHeaderCard
                    domainPickerSection
                    intentInputSection
                    durationAndLaunchSection

                    if !sessions.isEmpty {
                        recentSessionsSection
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 36)
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())
            .navigationTitle("Tunnel")
            .navigationBarTitleDisplayMode(.large)
            .fullScreenCover(isPresented: $viewModel.isBrowserPresented) {
                TunnelBrowserView(viewModel: viewModel)
            }
            .sensoryFeedback(.impact(weight: .medium), trigger: launchHapticTrigger)
        }
    }

    // MARK: - Header Telemetry
    private var instrumentHeaderCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 7, height: 7)

                Text("OPTICAL FILTER · READY")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(1.1)
                    .foregroundStyle(TunnelTheme.inkSecondary)

                Spacer()

                Text("\(sessions.count) LOGGED")
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            Text("Keep the signal.\nCut the feed.")
                .font(TunnelTypography.displayTitle)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .tunnelHairlineCard()
    }

    // MARK: - Target Domain Selector
    private var domainPickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TARGET DOMAIN")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            HStack(spacing: 8) {
                ForEach(TunnelPlatform.allCases) { platform in
                    let selected = viewModel.selectedPlatform == platform
                    Button {
                        viewModel.selectedPlatform = platform
                    } label: {
                        Text(platform.displayName)
                            .font(.subheadline.weight(selected ? .semibold : .medium))
                            .foregroundStyle(selected ? TunnelTheme.canvas : TunnelTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? TunnelTheme.inkPrimary : TunnelTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: TunnelTheme.compactCornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: TunnelTheme.compactCornerRadius, style: .continuous)
                                    .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Stripping: \(viewModel.selectedPlatform.strippedElementsSummary)")
                .font(TunnelTypography.telemetryMeta)
                .foregroundStyle(TunnelTheme.inkSecondary)
        }
    }

    // MARK: - Intent Input
    private var intentInputSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DECLARED INTENT")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(alignment: .leading, spacing: 8) {
                TextField(
                    "What are you opening \(viewModel.selectedPlatform.displayName) for?",
                    text: $viewModel.declaredIntent,
                    axis: .vertical
                )
                .lineLimit(1...3)
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .focused($intentFieldFocused)
                .submitLabel(.go)
                .onSubmit {
                    triggerSessionStart()
                }

                Divider()
                    .overlay(TunnelTheme.hairline)

                Text(intentExampleHint)
                    .font(TunnelTypography.telemetryMeta)
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }
            .padding(16)
            .tunnelHairlineCard()
        }
    }

    // MARK: - Duration & Primary Launch Action
    private var durationAndLaunchSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SESSION WINDOW")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            HStack(spacing: 8) {
                ForEach(TunnelDurationPreset.allCases) { preset in
                    let isSelected = viewModel.durationPreset == preset
                    Button {
                        viewModel.durationPreset = preset
                    } label: {
                        Text(preset.label)
                            .font(TunnelTypography.telemetryTimer)
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? TunnelTheme.signal : TunnelTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .tunnelHairlineCard(
                                cornerRadius: TunnelTheme.compactCornerRadius,
                                background: isSelected ? TunnelTheme.signal.opacity(0.08) : TunnelTheme.surface
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: TunnelTheme.compactCornerRadius, style: .continuous)
                                    .stroke(isSelected ? TunnelTheme.signal.opacity(0.6) : TunnelTheme.hairline, lineWidth: isSelected ? 1 : TunnelTheme.hairlineWidth)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Button {
                triggerSessionStart()
            } label: {
                HStack {
                    Text("Open \(viewModel.selectedPlatform.displayName) in Tunnel")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 15)
                .background(viewModel.canStartSession ? TunnelTheme.signal : TunnelTheme.inkTertiary.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: TunnelTheme.cornerRadius, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canStartSession)
        }
    }

    // MARK: - Recent Sessions Log
    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RECENT SESSIONS")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 0) {
                ForEach(Array(sessions.prefix(5).enumerated()), id: \.element.id) { index, session in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(session.declaredIntent)
                                .font(TunnelTypography.bodyMedium)
                                .foregroundStyle(TunnelTheme.inkPrimary)
                                .lineLimit(1)

                            Text("\(session.platform.displayName) • \(session.driftWarningsCount) cuts")
                                .font(TunnelTypography.telemetryMeta)
                                .monospacedDigit()
                                .foregroundStyle(TunnelTheme.inkTertiary)
                        }

                        Spacer()

                        Text(TunnelFormatter.mmss(max(session.elapsedSeconds, session.plannedDurationSeconds)))
                            .font(TunnelTypography.telemetryMeta)
                            .monospacedDigit()
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if index < min(4, sessions.count - 1) {
                        Divider()
                            .overlay(TunnelTheme.hairline)
                            .padding(.leading, 16)
                    }
                }
            }
            .tunnelHairlineCard()
        }
    }

    private var intentExampleHint: String {
        switch viewModel.selectedPlatform {
        case .youtube: return "e.g. Swift Concurrency actors lecture"
        case .instagram: return "e.g. Reply to Arun DM"
        case .reddit: return "e.g. r/iOSProgramming WKWebView cache solutions"
        case .x: return "e.g. Check WWDC SwiftData threads"
        }
    }

    private func triggerSessionStart() {
        guard viewModel.canStartSession else { return }
        intentFieldFocused = false
        launchHapticTrigger.toggle()
        viewModel.startSession(in: modelContext)
    }
}
