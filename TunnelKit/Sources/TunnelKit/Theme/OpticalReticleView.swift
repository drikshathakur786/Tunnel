import SwiftUI

/// Precision Canvas optical reticle inspired by rangefinder glass and telemetry instruments.
public struct OpticalReticleView: View {
    public enum Mode: Sendable {
        case standby
        case driftBlocked
    }

    public let mode: Mode

    public init(mode: Mode = .standby) {
        self.mode = mode
    }

    private var accentColor: Color {
        mode == .standby ? TunnelTheme.aligned : TunnelTheme.signal
    }

    public var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) * 0.44

            let ringFractions: [CGFloat] = [1.0, 0.72, 0.45]
            for (index, fraction) in ringFractions.enumerated() {
                let r = radius * fraction
                let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                let ringPath = Path(ellipseIn: rect)
                let opacity = index == 0 ? 0.25 : 0.45
                context.stroke(ringPath, with: .color(accentColor.opacity(opacity)), lineWidth: 0.9)
            }

            let tickCount = 32
            for i in 0..<tickCount {
                let angle = (Double(i) / Double(tickCount)) * (.pi * 2.0)
                let innerR = radius * (i % 4 == 0 ? 0.88 : 0.94)
                let outerR = radius * 1.03
                var tick = Path()
                tick.move(to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * innerR,
                    y: center.y + CGFloat(sin(angle)) * innerR
                ))
                tick.addLine(to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * outerR,
                    y: center.y + CGFloat(sin(angle)) * outerR
                ))
                context.stroke(tick, with: .color(accentColor.opacity(i % 4 == 0 ? 0.55 : 0.25)), lineWidth: 0.8)
            }

            var axis = Path()
            let axisExtent = mode == .driftBlocked ? radius * 1.35 : radius * 1.08
            axis.move(to: CGPoint(x: center.x - axisExtent, y: center.y))
            axis.addLine(to: CGPoint(x: center.x + axisExtent, y: center.y))
            axis.move(to: CGPoint(x: center.x, y: center.y - radius * 1.08))
            axis.addLine(to: CGPoint(x: center.x, y: center.y + radius * 1.08))
            context.stroke(axis, with: .color(accentColor.opacity(0.28)), lineWidth: 0.75)

            if mode == .standby {
                let dotRect = CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)
                context.fill(Path(ellipseIn: dotRect), with: .color(accentColor))
            } else {
                var slash = Path()
                slash.move(to: CGPoint(x: center.x - 6, y: center.y + 6))
                slash.addLine(to: CGPoint(x: center.x + 6, y: center.y - 6))
                context.stroke(slash, with: .color(accentColor), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Hardware aperture dial emblem used in Onboarding and Profile screens.
public struct OpticalApertureEmblem: View {
    public let size: CGFloat
    public let arcProgress: Double

    public init(size: CGFloat = 92, arcProgress: Double = 0.28) {
        self.size = size
        self.arcProgress = arcProgress
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(Color(hex: 0x0E0E10))
                .frame(width: size, height: size)

            Circle()
                .stroke(TunnelTheme.hairlineStrong, lineWidth: 1.0)
                .frame(width: size * 0.96, height: size * 0.96)

            Circle()
                .stroke(Color.white.opacity(0.10), lineWidth: 0.75)
                .frame(width: size * 0.72, height: size * 0.72)

            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                .frame(width: size * 0.48, height: size * 0.48)

            Circle()
                .trim(from: 0, to: arcProgress)
                .stroke(
                    TunnelTheme.signal,
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )
                .rotationEffect(.degrees(-135))
                .frame(width: size * 0.96, height: size * 0.96)

            Circle()
                .fill(TunnelTheme.signal)
                .frame(width: size * 0.14, height: size * 0.14)
        }
        .accessibilityHidden(true)
    }
}
