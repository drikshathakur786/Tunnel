import Charts
import SwiftData
import SwiftUI
import TunnelKit

struct PatternsView: View {
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    private struct HourBucket: Identifiable {
        let id: Int
        let slotLabel: String
        let score: Double
        let isPeak: Bool
        let isTrailing: Bool
    }

    private struct HeatmapCell: Identifiable {
        let id: String
        let dayLabel: String
        let blockLabel: String
        let intensity: Double
    }

    private var hourlyBuckets: [HourBucket] {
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
        let peakSet = Set(values.indices.sorted { values[$0] > values[$1] }.prefix(2))

        return values.enumerated().map { idx, val in
            HourBucket(
                id: idx,
                slotLabel: "\(idx)",
                score: max(0.08, val / maxVal),
                isPeak: peakSet.contains(idx),
                isTrailing: idx == values.count - 1 && !peakSet.contains(idx)
            )
        }
    }

    private var relapseHeatmapCells: [HeatmapCell] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEE"
        let blocks = ["6a", "12p", "6p", "11p"]

        var cells: [HeatmapCell] = []
        for offset in (0..<7).reversed() {
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            let dayLabel = String(dayFormatter.string(from: day).prefix(2)).uppercased()
            let daySessions = sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }

            for (blockIdx, block) in blocks.enumerated() {
                let blockCuts = daySessions.reduce(0) { sum, session in
                    let hour = calendar.component(.hour, from: session.startedAt)
                    let sessionBlock = hour < 12 ? 0 : (hour < 18 ? 1 : (hour < 22 ? 2 : 3))
                    return sessionBlock == blockIdx ? sum + max(1, session.driftWarningsCount) : sum
                }

                let baseline: Double = sessions.isEmpty
                    ? (blockIdx == 3 ? 0.75 : (blockIdx == 2 ? 0.38 : 0.12))
                    : 0.08
                let normalized = sessions.isEmpty ? baseline : min(1.0, Double(blockCuts) / 4.0)

                cells.append(
                    HeatmapCell(
                        id: "\(offset)-\(blockIdx)",
                        dayLabel: dayLabel,
                        blockLabel: block,
                        intensity: max(0.08, normalized)
                    )
                )
            }
        }
        return cells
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
                heatmapCard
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

    // MARK: - Swift Charts Hourly Drift Bar Chart
    private var hourlyDriftCard: some View {
        VStack(alignment: .leading, spacing: 14) {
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

            Chart(hourlyBuckets) { bucket in
                BarMark(
                    x: .value("Slot", bucket.slotLabel),
                    y: .value("Risk", bucket.score)
                )
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .foregroundStyle(
                    bucket.isPeak
                        ? TunnelTheme.signal
                        : (bucket.isTrailing ? TunnelTheme.signal.opacity(0.45) : TunnelTheme.surfaceRecessed)
                )
            }
            .chartXAxis(.hidden)
            .chartYAxis(.hidden)
            .frame(height: 116)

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

    // MARK: - Swift Charts 7D Relapse Window Heatmap
    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RELAPSE WINDOWS")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.inkTertiary)

                Spacer()

                Text(sessions.isEmpty ? "BASELINE" : "\(sessions.count) SESSIONS")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            Chart(relapseHeatmapCells) { cell in
                RectangleMark(
                    x: .value("Day", cell.dayLabel),
                    y: .value("Block", cell.blockLabel),
                    width: .ratio(0.84),
                    height: .ratio(0.76)
                )
                .cornerRadius(4)
                .foregroundStyle(
                    cell.intensity >= 0.65
                        ? TunnelTheme.signal
                        : (cell.intensity >= 0.30
                            ? TunnelTheme.signal.opacity(0.45)
                            : TunnelTheme.surfaceRecessed)
                )
            }
            .chartXAxis {
                AxisMarks { _ in
                    AxisValueLabel()
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { _ in
                    AxisValueLabel()
                        .font(.system(size: 9, weight: .medium, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
            }
            .frame(height: 112)
        }
        .padding(16)
        .tunnelHairlineCard(cornerRadius: 18, background: TunnelTheme.surface)
    }

    // MARK: - Live Activity Preview Card
    private var liveActivitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("LIVE ACTIVITY")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 14) {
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
