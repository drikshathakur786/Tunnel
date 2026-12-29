import SwiftData
import SwiftUI
import TunnelKit

struct PatternsView: View {
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    private struct HourBucket: Identifiable {
        let id: Int
        let hourLabel: String
        let score: Double
        let isPeak: Bool
        let isOutlinedTail: Bool
    }

    private var hourlyBuckets: [HourBucket] {
        // Group sessions into 12 two-hour slots across the day (08:00 -> 00:00)
        var counts = Array(repeating: 0, count: 12)
        for session in sessions {
            let hour = Calendar.current.component(.hour, from: session.startedAt)
            let slot = max(0, min(11, (hour >= 8 ? hour - 8 : hour + 16) / 2))
            counts[slot] += max(1, session.driftWarningsCount)
        }

        let hasLiveData = counts.contains(where: { $0 > 0 })
        let values: [Double] = hasLiveData
            ? counts.map { Double($0) }
            : [0.10, 0.14, 0.10, 0.22, 0.15, 0.18, 0.26, 0.34, 0.45, 0.78, 0.92, 0.38]

        let maxVal = max(values.max() ?? 1.0, 1.0)
        let sortedIndices = values.indices.sorted { values[$0] > values[$1] }
        let peakSet = Set(sortedIndices.prefix(2))

        return values.enumerated().map { idx, val in
            HourBucket(
                id: idx,
                hourLabel: "\(idx)",
                score: max(0.08, val / maxVal),
                isPeak: peakSet.contains(idx),
                isOutlinedTail: idx == values.count - 1 && !peakSet.contains(idx)
            )
        }
    }

    private var peakWindowLabel: String {
        if let top = sessions.max(by: { $0.driftWarningsCount < $1.driftWarningsCount }),
           top.driftWarningsCount > 0 {
            let hour = Calendar.current.component(.hour, from: top.startedAt)
            return formatWindow(startHour: hour)
        }
        return "11 PM – 12 AM"
    }

    private var activeSnapshot: TunnelActiveSessionSnapshot? {
        TunnelSharedState.loadActiveSession()
    }

    private var liveCardIntent: String {
        if let active = activeSnapshot, active.isActive {
            return active.declaredIntent
        }
        return sessions.first?.declaredIntent ?? "Swift Concurrency actors"
    }

    private var liveCardCountdown: String {
        if let active = activeSnapshot, active.isActive {
            let remaining = max(0, Int(active.targetEndDate.timeIntervalSinceNow))
            return TunnelFormatter.mmss(remaining)
        }
        if let last = sessions.first {
            return TunnelFormatter.mmss(last.plannedDurationSeconds)
        }
        return "25:00"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerRow
                hourlyDriftCard
                liveActivitySection
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 104)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    // MARK: - Header
    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Patterns")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            Text("7D")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Peak Drift Bar Card
    private var hourlyDriftCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("PEAK DRIFT")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Spacer()

                Text(peakWindowLabel)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(0.4)
                    .foregroundStyle(TunnelTheme.signal)
            }

            HStack(alignment: .bottom, spacing: 6) {
                ForEach(hourlyBuckets) { bucket in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(barFill(bucket))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(
                                    bucket.isOutlinedTail ? TunnelTheme.signal : Color.clear,
                                    lineWidth: 1.0
                                )
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: max(14, CGFloat(bucket.score) * 116))
                }
            }
            .frame(height: 120, alignment: .bottom)

            HStack {
                Text("08:00")
                Spacer()
                Text("16:00")
                Spacer()
                Text("00:00")
                    .foregroundStyle(TunnelTheme.signal)
            }
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(TunnelTheme.inkTertiary)
        }
        .padding(16)
        .tunnelHairlineCard(cornerRadius: 18, background: TunnelTheme.surface)
    }

    private func barFill(_ bucket: HourBucket) -> Color {
        if bucket.isPeak {
            return TunnelTheme.signal
        }
        if bucket.isOutlinedTail {
            return TunnelTheme.signalTint.opacity(0.45)
        }
        return TunnelTheme.surfaceRecessed
    }

    // MARK: - Live Activity Preview Card
    private var liveActivitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LIVE ACTIVITY")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 14) {
                // Dynamic Island Compact Pill Preview
                HStack(spacing: 10) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(TunnelTheme.signal)
                            .frame(width: 5, height: 5)
                        Text("TUNNEL")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                    }

                    Text(liveCardCountdown)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(TunnelTheme.signal)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(TunnelTheme.canvas)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(TunnelTheme.hairline, lineWidth: TunnelTheme.hairlineWidth)
                )

                // Lock Screen Activity Card Preview
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(TunnelTheme.signal)
                                .frame(width: 5, height: 5)
                            Text("INTENT LOCKED")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .tracking(0.8)
                                .foregroundStyle(TunnelTheme.signal)
                        }

                        Text(liveCardIntent)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 10)

                    Text(liveCardCountdown)
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(TunnelTheme.inkPrimary)
                }
                .padding(14)
                .tunnelHairlineCard(cornerRadius: 14, background: TunnelTheme.surfaceRecessed)
            }
            .padding(16)
            .tunnelHairlineCard(cornerRadius: 18, background: TunnelTheme.surface)
        }
    }

    private func formatWindow(startHour: Int) -> String {
        let nextHour = (startHour + 1) % 24
        return "\(hourString(startHour)) – \(hourString(nextHour))"
    }

    private func hourString(_ hour24: Int) -> String {
        let period = hour24 >= 12 ? "PM" : "AM"
        let h12 = hour24 % 12 == 0 ? 12 : hour24 % 12
        return "\(h12) \(period)"
    }
}
