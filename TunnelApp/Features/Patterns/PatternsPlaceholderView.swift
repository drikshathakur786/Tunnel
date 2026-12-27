import SwiftData
import SwiftUI
import TunnelKit

struct PatternsPlaceholderView: View {
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("RELAPSE TELEMETRY · STANDBY")
                            .font(TunnelTypography.telemetryMeta)
                            .tracking(1.1)
                            .foregroundStyle(TunnelTheme.inkTertiary)

                        Text("Intent vs. Drift Diagnostics")
                            .font(.headline)
                            .foregroundStyle(TunnelTheme.inkPrimary)

                        Text("Logged sessions: \(sessions.count). Time-of-day drift charts and bypass diagnostics will populate as you complete sessions.")
                            .font(TunnelTypography.body)
                            .monospacedDigit()
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .tunnelHairlineCard()
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
            .background(TunnelTheme.canvas.ignoresSafeArea())
            .navigationTitle("Patterns")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}
