import ActivityKit
import SwiftUI
import TunnelKit
import WidgetKit

struct TunnelLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TunnelLiveActivityAttributes.self) { context in
            LockScreenLiveActivityView(context: context)
                .activityBackgroundTint(Color(red: 10 / 255, green: 10 / 255, blue: 11 / 255))
                .activitySystemActionForegroundColor(Color(red: 255 / 255, green: 77 / 255, blue: 28 / 255))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(accentColor(for: context.state.alignmentState))
                            .frame(width: 7, height: 7)
                        Text(context.attributes.platformName.uppercased())
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date()...context.attributes.targetEndDate, countsDown: true)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .frame(maxWidth: 68, alignment: .trailing)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.attributes.declaredIntent)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        HStack {
                            Text(statusLabel(for: context.state.alignmentState))
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(accentColor(for: context.state.alignmentState))
                            Spacer()
                            Text("\(context.state.blockedCount) CUT")
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }
                }
            } compactLeading: {
                HStack(spacing: 4) {
                    Image(systemName: "scope")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accentColor(for: context.state.alignmentState))
                }
            } compactTrailing: {
                Text(timerInterval: Date()...context.attributes.targetEndDate, countsDown: true)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(width: 44, alignment: .trailing)
            } minimal: {
                Image(systemName: "scope")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(red: 255 / 255, green: 77 / 255, blue: 28 / 255))
            }
            .keylineTint(Color(red: 255 / 255, green: 77 / 255, blue: 28 / 255))
        }
    }

    private func accentColor(for alignment: String) -> Color {
        switch alignment {
        case "drifted":
            return Color(red: 255 / 255, green: 77 / 255, blue: 28 / 255)
        case "checking":
            return Color(red: 245 / 255, green: 158 / 255, blue: 11 / 255)
        default:
            return Color(red: 31 / 255, green: 157 / 255, blue: 104 / 255)
        }
    }

    private func statusLabel(for alignment: String) -> String {
        switch alignment {
        case "drifted":
            return "DRIFT FROZEN"
        case "checking":
            return "AI VERIFYING"
        default:
            return "INTENT LOCKED"
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let context: ActivityViewContext<TunnelLiveActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "scope")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 255 / 255, green: 77 / 255, blue: 28 / 255))
                    Text("TUNNEL  •  \(context.attributes.platformName.uppercased())")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.65))
                }

                Spacer()

                Text("\(context.state.blockedCount) FEED CUTS")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.55))
            }

            HStack(alignment: .firstTextBaseline) {
                Text(context.attributes.declaredIntent)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Spacer()

                Text(timerInterval: Date()...context.attributes.targetEndDate, countsDown: true)
                    .font(.system(size: 20, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .frame(width: 78, alignment: .trailing)
            }
        }
        .padding(16)
    }
}
