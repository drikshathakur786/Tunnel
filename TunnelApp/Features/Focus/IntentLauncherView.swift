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

    private var cutsTodayCount: Int {
        let startOfDay = Calendar.current.startOfDay(for: Date())
        return sessions
            .filter { $0.startedAt >= startOfDay }
            .reduce(0) { $0 + $1.driftWarningsCount }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                brandTopHeader
                instrumentHeroCard
                domainPickerSection
                intentInputSection
                durationAndLaunchSection

                if !sessions.isEmpty {
                    recentSessionsSection
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 104)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .fullScreenCover(isPresented: $viewModel.isBrowserPresented) {
            TunnelBrowserView(viewModel: viewModel)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: launchHapticTrigger)
    }

    // MARK: - Editorial Header (Figma TNL/01 + Crosshair Glyph)
    private var brandTopHeader: some View {
        HStack(alignment: .center) {
            HStack(spacing: 8) {
                Image(systemName: "scope")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkPrimary)

                Text("Tunnel")
                    .font(.system(size: 24, weight: .bold, design: .default))
                    .foregroundStyle(TunnelTheme.inkPrimary)
            }

            Spacer()

            Text("TNL / 01")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Hero Card (Stitch Telemetry + Figma Optical Reticle)
    private var instrumentHeroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 7, height: 7)

                Text("OPTICAL FILTER · READY")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(1.0)
                    .foregroundStyle(TunnelTheme.aligned)

                Spacer()

                Text("F/01")
                    .font(TunnelTypography.telemetryMeta)
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            HStack(alignment: .center, spacing: 12) {
                Text("Keep the signal.\nCut the feed.")
                    .font(TunnelTypography.displayTitle)
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                OpticalReticleView(mode: .standby)
                    .frame(width: 82, height: 82)
            }

            Divider()
                .overlay(TunnelTheme.hairline)

            HStack(spacing: 18) {
                metricInline(value: "04", label: "DOMAINS", accent: TunnelTheme.inkPrimary)
                metricInline(
                    value: String(format: "%02d", cutsTodayCount),
                    label: "CUT TODAY",
                    accent: TunnelTheme.inkPrimary
                )
                Spacer()
                metricInline(value: "\(sessions.count)", label: "LOGGED", accent: TunnelTheme.aligned)
            }
        }
        .padding(18)
        .tunnelHairlineCard()
    }

    private func metricInline(value: String, label: String, accent: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(accent)

            Text(label)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - 01 Target Domain (Stitch Capsule Pills + Figma Numbering)
    private var domainPickerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("01   TARGET DOMAIN")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
                .foregroundStyle(TunnelTheme.inkTertiary)

            HStack(spacing: 8) {
                ForEach(TunnelPlatform.allCases) { platform in
                    let selected = viewModel.selectedPlatform == platform
                    Button {
                        viewModel.selectedPlatform = platform
                    } label: {
                        Text(platform.displayName)
                            .font(.subheadline.weight(selected ? .semibold : .medium))
                            .foregroundStyle(selected ? TunnelTheme.canvas : TunnelTheme.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? TunnelTheme.inkPrimary : TunnelTheme.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(selected ? Color.clear : TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Stripping: \(viewModel.selectedPlatform.strippedElementsSummary)")
                .font(TunnelTypography.telemetryMeta)
                .foregroundStyle(TunnelTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - 02 Declared Intent
    private var intentInputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("02   DECLARED INTENT")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
                .foregroundStyle(TunnelTheme.inkTertiary)

            HStack(spacing: 10) {
                Image(systemName: "scope")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(TunnelTheme.inkTertiary)

                TextField(
                    intentExampleHint,
                    text: $viewModel.declaredIntent,
                    axis: .vertical
                )
                .lineLimit(1...2)
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .focused($intentFieldFocused)
                .submitLabel(.go)
                .onSubmit {
                    triggerSessionStart()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .tunnelHairlineCard(
                cornerRadius: 12,
                background: TunnelTheme.surface,
                borderColor: intentFieldFocused ? TunnelTheme.inkSecondary : TunnelTheme.hairline
            )

            Text("Use a specific goal so Tunnel can block feed drift cleanly.")
                .font(.caption)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - 03 Session Window & Primary CTA
    private var durationAndLaunchSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("03   SESSION WINDOW")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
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
                            .foregroundStyle(isSelected ? TunnelTheme.inkPrimary : TunnelTheme.inkSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(isSelected ? TunnelTheme.signal.opacity(0.08) : TunnelTheme.surface)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(isSelected ? TunnelTheme.signal : TunnelTheme.hairline, lineWidth: isSelected ? 1.1 : TunnelTheme.hairlineWidth)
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
                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 15)
                .background(viewModel.canStartSession ? TunnelTheme.signal : TunnelTheme.inkTertiary.opacity(0.35))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!viewModel.canStartSession)

            HStack(spacing: 6) {
                Image(systemName: "lock")
                    .font(.system(size: 10, weight: .semibold))
                Text("LOCKS TO YOUR INTENT UNTIL YOU END")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .tracking(0.8)
            }
            .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Recent Sessions (Stitch Layout)
    private var recentSessionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("RECENT SESSIONS")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.0)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 0) {
                ForEach(Array(sessions.prefix(4).enumerated()), id: \.element.id) { index, session in
                    HStack(spacing: 12) {
                        Text(session.declaredIntent)
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .lineLimit(1)

                        Spacer()

                        Text("\(session.plannedDurationSeconds / 60)m  •  \(session.driftWarningsCount) CUT")
                            .font(TunnelTypography.telemetryMeta)
                            .monospacedDigit()
                            .foregroundStyle(TunnelTheme.inkTertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)

                    if index < min(3, sessions.count - 1) {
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
        case .youtube: return "e.g. Learning Swift Concurrency actors"
        case .instagram: return "e.g. Reply to client DM"
        case .reddit: return "e.g. WKWebView cache solutions"
        case .x: return "e.g. WWDC SwiftData threads"
        }
    }

    private func triggerSessionStart() {
        guard viewModel.canStartSession else { return }
        intentFieldFocused = false
        launchHapticTrigger.toggle()
        viewModel.startSession(in: modelContext)
    }
}
