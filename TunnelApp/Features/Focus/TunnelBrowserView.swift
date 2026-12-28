import SwiftData
import SwiftUI
import TunnelKit

struct TunnelBrowserView: View {
    @Environment(\.modelContext) private var modelContext
    @ObservedObject var viewModel: TunnelSessionViewModel

    @State private var controls = TunnelBrowserControls()
    @State private var hapticEndTrigger = false
    @State private var hapticBlockTrigger = false

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topStatusBar

                Divider()
                    .overlay(TunnelTheme.hairline)

                if let url = viewModel.activeTargetURL {
                    TunnelWebView(
                        initialURL: url,
                        platform: viewModel.selectedPlatform,
                        onBlockedNavigation: { reason, path in
                            hapticBlockTrigger.toggle()
                            viewModel.recordBlockedNavigation(reason: reason, blockedPath: path)
                        },
                        onPageTelemetry: { urlString, title in
                            viewModel.updatePageTelemetry(urlString: urlString, title: title)
                        },
                        onControlsReady: { controls = $0 }
                    )
                    .ignoresSafeArea(edges: .bottom)
                }
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())

            // Floating iOS 26 Liquid Glass HUD
            floatingTunnelHUD
                .padding(.horizontal, 16)
                .padding(.bottom, 12)

            // Drift / Algorithmic Feed Intercept Overlay (Figma #3 x Stitch #3 Hybrid)
            if let blockedReason = viewModel.activeBlockedOverlayReason {
                driftInterceptOverlay(reason: blockedReason)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    .onAppear {
                        controls.pauseAllMedia()
                    }
            }
        }
        .onChange(of: viewModel.activeBlockedOverlayReason) { _, newValue in
            if newValue != nil {
                controls.pauseAllMedia()
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.88), value: viewModel.activeBlockedOverlayReason)
        .sensoryFeedback(.warning, trigger: hapticBlockTrigger)
        .sensoryFeedback(.impact(weight: .medium), trigger: hapticEndTrigger)
    }

    // MARK: - Top Telemetry Bar (Stitch #2 Style)
    private var topStatusBar: some View {
        HStack(spacing: 10) {
            Button {
                controls.goBack()
            } label: {
                Image(systemName: "arrow.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 30, height: 30)
                    .tunnelHairlineCard(cornerRadius: 15, background: TunnelTheme.surfaceRecessed)
            }
            .accessibilityLabel("Navigate back")

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    Text(viewModel.currentPageHost.uppercased())
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(TunnelTheme.inkTertiary)

                    alignmentStatusPill
                }

                Text(viewModel.currentPageTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            // Cut Counter Pill
            Text(String(format: "%02d CUT", viewModel.blockedCount))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.signal)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(TunnelTheme.signalTint.opacity(0.65))
                .clipShape(Capsule())
                .overlay(
                    Capsule().stroke(TunnelTheme.signal.opacity(0.6), lineWidth: 0.8)
                )

            Button {
                controls.reload()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("Reload page")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(TunnelTheme.surface)
    }

    // MARK: - Bottom Liquid Glass HUD (Stitch #2 + Lock Telemetry)
    private var floatingTunnelHUD: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(TunnelTheme.signal)
                .frame(width: 7, height: 7)

            VStack(alignment: .leading, spacing: 2) {
                Text("INTENT LOCKED")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.signal)

                Text(viewModel.trimmedIntent)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(TunnelFormatter.mmss(viewModel.remainingSeconds))
                .font(TunnelTypography.telemetryTimer)
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkPrimary)

            Button {
                hapticEndTrigger.toggle()
                viewModel.endSession(in: modelContext)
            } label: {
                Text("End")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(TunnelTheme.signal)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .tunnelGlass(cornerRadius: 28)
    }

    // MARK: - Drift Blocked Modal (Figma #3 x Stitch #3 Hybrid)
    private func driftInterceptOverlay(reason: String) -> some View {
        ZStack {
            Rectangle()
                .fill(Color.black.opacity(0.68))
                .background(.ultraThinMaterial)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(TunnelTheme.signal)
                            .frame(width: 6, height: 6)
                        Text("DRIFT BLOCKED")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .tracking(0.8)
                            .foregroundStyle(TunnelTheme.signal)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(TunnelTheme.signalTint)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(TunnelTheme.signal.opacity(0.5), lineWidth: 0.75)
                    )

                    Spacer()

                    Text("CUT / \(String(format: "%03d", viewModel.blockedCount))")
                        .font(TunnelTypography.telemetryMeta)
                        .monospacedDigit()
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }

                OpticalReticleView(mode: .driftBlocked)
                    .frame(height: 112)
                    .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("\(reason).")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    Text(
                        viewModel.blockedExplanation.isEmpty
                        ? "Algorithmic feeds sit outside your declared session window. Your focus timer is still active."
                        : viewModel.blockedExplanation
                    )
                        .font(TunnelTypography.body)
                        .foregroundStyle(TunnelTheme.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(TunnelTheme.aligned)
                            .frame(width: 5, height: 5)
                        Text("DECLARED INTENT")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.aligned)
                    }

                    Text(viewModel.trimmedIntent)
                        .font(TunnelTypography.bodyMedium)
                        .foregroundStyle(TunnelTheme.inkPrimary)

                    if !viewModel.blockedItemTitle.isEmpty {
                        Divider().overlay(TunnelTheme.hairline)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(TunnelTheme.signal)
                                .frame(width: 5, height: 5)
                            Text("BLOCKED TITLE")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.signal)
                        }
                        Text(viewModel.blockedItemTitle)
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .lineLimit(2)
                    }

                    if !viewModel.blockedURLPath.isEmpty {
                        Divider().overlay(TunnelTheme.hairline)
                        HStack {
                            Text(viewModel.blockedURLPath.uppercased())
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(TunnelTheme.inkTertiary)
                                .lineLimit(1)
                            Spacer()
                            Text("DENIED")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.signal)
                        }
                    }
                }
                .padding(14)
                .tunnelHairlineCard(cornerRadius: 12, background: TunnelTheme.surfaceRecessed)

                VStack(spacing: 10) {
                    Button {
                        if !viewModel.blockedItemTitle.isEmpty, let entryURL = viewModel.activeTargetURL {
                            controls.loadURL(entryURL)
                        }
                        viewModel.dismissBlockedOverlay()
                    } label: {
                        HStack {
                            Text(viewModel.blockedItemTitle.isEmpty ? "Back to session" : "Return to Search")
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "arrow.right")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(TunnelTheme.signal)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        hapticEndTrigger.toggle()
                        viewModel.endSession(in: modelContext)
                    } label: {
                        Text("End Session")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .tunnelHairlineCard(cornerRadius: 12, background: TunnelTheme.surfaceRecessed)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(20)
            .tunnelHairlineCard(
                cornerRadius: 20,
                background: TunnelTheme.surface,
                borderColor: TunnelTheme.signal.opacity(0.65)
            )
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var alignmentStatusPill: some View {
        switch viewModel.alignmentBadge {
        case .aligned:
            HStack(spacing: 4) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 5, height: 5)
                Text("ALIGNED")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TunnelTheme.aligned)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(TunnelTheme.alignedTint)
            .clipShape(Capsule())
        case .checking:
            HStack(spacing: 4) {
                ProgressView()
                    .controlSize(.mini)
                Text("VERIFYING")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(TunnelTheme.surfaceRecessed)
            .clipShape(Capsule())
        case .drifted:
            HStack(spacing: 4) {
                Circle()
                    .fill(TunnelTheme.signal)
                    .frame(width: 5, height: 5)
                Text("DRIFT")
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(TunnelTheme.signal)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(TunnelTheme.signalTint)
            .clipShape(Capsule())
        }
    }
}
