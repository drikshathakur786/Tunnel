import SwiftData
import SwiftUI
import TunnelKit
import UIKit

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
                        onBlockedNavigation: { reason in
                            hapticBlockTrigger.toggle()
                            viewModel.recordBlockedNavigation(reason: reason)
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

            VStack(spacing: 10) {
                if let blockedReason = viewModel.lastBlockedReason {
                    blockedNoticeBanner(reason: blockedReason)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                floatingTunnelHUD
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 14)
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.88), value: viewModel.lastBlockedReason)
        .sensoryFeedback(.warning, trigger: hapticBlockTrigger)
        .sensoryFeedback(.impact(weight: .medium), trigger: hapticEndTrigger)
    }

    private var topStatusBar: some View {
        HStack(spacing: 10) {
            Button {
                controls.goBack()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("Navigate back")

            VStack(alignment: .leading, spacing: 1) {
                Text(viewModel.currentPageHost.uppercased())
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(0.8)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Text(viewModel.currentPageTitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(TunnelTheme.inkPrimary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 10, weight: .bold))
                Text("\(viewModel.blockedCount) CUT")
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
            }
            .foregroundStyle(viewModel.blockedCount > 0 ? TunnelTheme.signal : TunnelTheme.inkTertiary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .tunnelHairlineCard(cornerRadius: 6, background: TunnelTheme.surface)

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

    private func blockedNoticeBanner(reason: String) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(TunnelTheme.signal)
                .frame(width: 6, height: 6)

            Text(reason)
                .font(.caption.weight(.semibold))
                .foregroundStyle(TunnelTheme.inkPrimary)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .tunnelGlass(cornerRadius: 16)
    }

    private var floatingTunnelHUD: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(TunnelTheme.signal)
                .frame(width: 8, height: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text("INTENT LOCKED")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(TunnelTheme.inkTertiary)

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
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .tunnelHairlineCard(cornerRadius: 8, background: TunnelTheme.surfaceRecessed)

            Button {
                hapticEndTrigger.toggle()
                viewModel.endSession(in: modelContext)
            } label: {
                Text("End")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(TunnelTheme.signal)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .tunnelGlass(cornerRadius: 24)
    }
}
