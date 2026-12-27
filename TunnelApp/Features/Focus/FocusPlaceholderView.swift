import SwiftData
import SwiftUI
import TunnelKit

struct FocusPlaceholderView: View {
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    statusHeaderCard
                    supportedChannelsCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())
            .navigationTitle("Tunnel")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private var statusHeaderCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle()
                    .fill(TunnelTheme.aligned)
                    .frame(width: 7, height: 7)

                Text("OPTICAL FILTER · STANDBY")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(1.1)
                    .foregroundStyle(TunnelTheme.inkSecondary)

                Spacer()

                Text("v0.1 DEV")
                    .font(TunnelTypography.telemetryMeta)
                    .foregroundStyle(TunnelTheme.signal)
            }

            Text("Keep the signal.\nCut the feed.")
                .font(TunnelTypography.displayTitle)
                .foregroundStyle(TunnelTheme.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Intent-gated WebKit engine ready. Active feed-stripping browser and URL rules are coming next.")
                .font(TunnelTypography.body)
                .foregroundStyle(TunnelTheme.inkSecondary)

            Divider()
                .overlay(TunnelTheme.hairline)

            HStack {
                metricBlock(title: "SESSIONS", value: "\(sessions.count)")
                Spacer()
                metricBlock(title: "ENGINE", value: "READY")
                Spacer()
                metricBlock(title: "CLOUD", value: AppSecrets.isCloudConfigured ? "LINKED" : "LOCAL")
            }
        }
        .padding(18)
        .tunnelHairlineCard()
    }

    private var supportedChannelsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TARGET DOMAINS")
                .font(TunnelTypography.telemetryMeta)
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 0) {
                ForEach(Array(TunnelPlatform.allCases.enumerated()), id: \.element.id) { index, platform in
                    HStack(spacing: 12) {
                        Text(platform.displayName)
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)

                        Spacer()

                        Text(platform.strippedElementsSummary)
                            .font(TunnelTypography.telemetryMeta)
                            .foregroundStyle(TunnelTheme.inkTertiary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)

                    if index < TunnelPlatform.allCases.count - 1 {
                        Divider()
                            .overlay(TunnelTheme.hairline)
                            .padding(.leading, 16)
                    }
                }
            }
            .tunnelHairlineCard()
        }
    }

    private func metricBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(TunnelTypography.telemetryMeta)
                .foregroundStyle(TunnelTheme.inkTertiary)
            Text(value)
                .font(TunnelTypography.telemetryTimer)
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkPrimary)
        }
    }
}
