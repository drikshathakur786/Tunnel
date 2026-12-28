import Charts
import SwiftData
import SwiftUI
import TunnelKit

struct PatternsView: View {
    @Query(sort: \TunnelSessionRecord.startedAt, order: .reverse)
    private var sessions: [TunnelSessionRecord]

    private struct DailyFocusBucket: Identifiable {
        let id: Date
        let dayLabel: String
        let minutes: Int
        let isToday: Bool
    }

    private var totalMinutes: Int {
        let totalSecs = sessions.reduce(0) { $0 + max($1.elapsedSeconds, 0) }
        return totalSecs / 60
    }

    private var totalCuts: Int {
        sessions.reduce(0) { $0 + $1.driftWarningsCount }
    }

    private var activeDaysCount: Int {
        let days = Set(sessions.map { Calendar.current.startOfDay(for: $0.startedAt) })
        return days.count
    }

    private var formattedFocusDuration: String {
        let hrs = totalMinutes / 60
        let mins = totalMinutes % 60
        return "\(hrs)h  \(String(format: "%02d", mins))m"
    }

    private var dailyBuckets: [DailyFocusBucket] {
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEEE"

        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { return nil }
            let daySessions = sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: day) }
            let mins = daySessions.reduce(0) { $0 + max($1.elapsedSeconds, 60) } / 60
            return DailyFocusBucket(
                id: day,
                dayLabel: formatter.string(from: day),
                minutes: mins,
                isToday: offset == 0
            )
        }
    }

    private var platformCutsBreakdown: [(name: String, cuts: Int)] {
        TunnelPlatform.allCases
            .map { platform in
                let cuts = sessions
                    .filter { $0.platform == platform }
                    .reduce(0) { $0 + $1.driftWarningsCount }
                return (platform.displayName, cuts)
            }
            .sorted { $0.cuts > $1.cuts }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerRow
                summaryMetricsCard
                dailyFocusChartCard
                filteredDomainsCard
                liveActivityPreviewCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 104)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
    }

    private var headerRow: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Patterns")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(TunnelTheme.inkPrimary)

            Spacer()

            Text("TNL / 05  •  7-DAY")
                .font(TunnelTypography.telemetryMeta)
                .tracking(0.8)
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Top Protected Focus Time Card (Figma #5)
    private var summaryMetricsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PROTECTED FOCUS TIME")
                .font(TunnelTypography.telemetryMeta)
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            HStack(alignment: .center) {
                Text(formattedFocusDuration)
                    .font(.system(size: 32, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkPrimary)

                Spacer()

                Text("\(String(format: "%02d", sessions.count)) SESSIONS")
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .tunnelHairlineCard(cornerRadius: 8, background: TunnelTheme.surfaceRecessed)
            }

            Divider().overlay(TunnelTheme.hairline)

            HStack {
                telemetryStat(value: String(format: "%03d", totalCuts), label: "FEED CUTS")
                Spacer()
                telemetryStat(value: String(format: "%03d", sessions.filter { $0.endedAt != nil }.count), label: "COMPLETED")
                Spacer()
                telemetryStat(value: String(format: "%03d", activeDaysCount), label: "DAYS ACTIVE")
            }
        }
        .padding(18)
        .tunnelHairlineCard()
    }

    private func telemetryStat(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value)
                .font(.system(size: 20, weight: .medium, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(TunnelTheme.inkPrimary)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(TunnelTheme.inkTertiary)
        }
    }

    // MARK: - Swift Charts 7-Day Focus Histogram (Figma #5 x Stitch #5)
    private var dailyFocusChartCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("FOCUS BY DAY")
                    .font(TunnelTypography.telemetryMeta)
                    .tracking(0.9)
                    .foregroundStyle(TunnelTheme.inkTertiary)
                Spacer()
                Text("MIN / DAY")
                    .font(TunnelTypography.telemetryMeta)
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }

            Chart(dailyBuckets) { bucket in
                BarMark(
                    x: .value("Day", bucket.dayLabel),
                    y: .value("Minutes", max(bucket.minutes, 1))
                )
                .foregroundStyle(bucket.isToday ? TunnelTheme.signal : TunnelTheme.inkPrimary.opacity(bucket.minutes > 0 ? 0.85 : 0.16))
                .cornerRadius(4)
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                        .foregroundStyle(TunnelTheme.hairline)
                    AxisValueLabel()
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkTertiary)
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel()
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(TunnelTheme.inkSecondary)
                }
            }
            .frame(height: 150)
        }
        .padding(18)
        .tunnelHairlineCard()
    }

    // MARK: - Filtered Breakdown
    private var filteredDomainsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("01   BY TARGET DOMAIN")
                .font(TunnelTypography.telemetryMeta)
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 0) {
                ForEach(Array(platformCutsBreakdown.enumerated()), id: \.offset) { index, item in
                    HStack {
                        Text(item.name)
                            .font(TunnelTypography.bodyMedium)
                            .foregroundStyle(TunnelTheme.inkPrimary)
                        Spacer()
                        Text("\(String(format: "%02d", item.cuts)) CUTS")
                            .font(TunnelTypography.telemetryMeta)
                            .monospacedDigit()
                            .foregroundStyle(item.cuts > 0 ? TunnelTheme.signal : TunnelTheme.inkTertiary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                    if index < platformCutsBreakdown.count - 1 {
                        Divider()
                            .overlay(TunnelTheme.hairline)
                            .padding(.leading, 16)
                    }
                }
            }
            .tunnelHairlineCard()
        }
    }

    // MARK: - Lock Screen / Dynamic Island Preview (Stitch #5)
    private var liveActivityPreviewCard: some View {
        let latestIntent = sessions.first?.declaredIntent ?? "Learning Swift Concurrency actors"
        let latestPlatform = sessions.first?.platform.displayName.uppercased() ?? "YOUTUBE"
        let latestCuts = sessions.first?.driftWarningsCount ?? 0

        return VStack(alignment: .leading, spacing: 10) {
            Text("LIVE ACTIVITY PREVIEW")
                .font(TunnelTypography.telemetryMeta)
                .tracking(0.9)
                .foregroundStyle(TunnelTheme.inkTertiary)

            VStack(spacing: 12) {
                // Dynamic Island Pill Mockup
                HStack(spacing: 8) {
                    Circle()
                        .fill(TunnelTheme.signal)
                        .frame(width: 6, height: 6)
                    Text("TUNNEL")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    Text("25:00")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(TunnelTheme.signal)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Color.black)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(TunnelTheme.hairline, lineWidth: 0.75))

                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(TunnelTheme.signal)
                                .frame(width: 5, height: 5)
                            Text("INTENT LOCKED")
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(TunnelTheme.signal)
                        }
                        Text(latestIntent)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(TunnelTheme.inkPrimary)
                            .lineLimit(1)
                        Text("\(latestPlatform)  •  \(latestCuts) CUT")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                    }

                    Spacer()

                    Text("25:00")
                        .font(.system(size: 20, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(TunnelTheme.inkPrimary)
                }
                .padding(14)
                .tunnelHairlineCard(cornerRadius: 12, background: TunnelTheme.surfaceRecessed)
            }
            .padding(16)
            .tunnelHairlineCard()
        }
    }
}
