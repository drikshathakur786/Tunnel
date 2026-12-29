import SwiftUI
import TunnelKit

struct OnboardingFlowView: View {
    let onComplete: () -> Void

    @State private var step = 0
    @State private var selectedFeedTier: FeedTimeTier = .twoToFour
    @State private var selectedPlatforms: Set<TunnelPlatform> = [.youtube, .instagram, .x]

    private enum FeedTimeTier: String, CaseIterable, Identifiable {
        case underOne = "Under 1 hour"
        case oneToTwo = "1 – 2 hours"
        case twoToFour = "2 – 4 hours"
        case fourPlus = "4+ hours"

        var id: String { rawValue }

        var shortBadge: String {
            switch self {
            case .underOne: return "< 1H / DAY"
            case .oneToTwo: return "1–2H / DAY"
            case .twoToFour: return "2–4H / DAY"
            case .fourPlus: return "4H+ / DAY"
            }
        }

        var dailyLabel: String {
            switch self {
            case .underOne: return "50m / day"
            case .oneToTwo: return "1h 40m / day"
            case .twoToFour: return "3h 10m / day"
            case .fourPlus: return "4h 40m / day"
            }
        }

        var reclaimedDaysPerYear: Int {
            switch self {
            case .underOne: return 11
            case .oneToTwo: return 22
            case .twoToFour: return 34
            case .fourPlus: return 52
            }
        }

        var reclaimedHoursPerYear: Int {
            reclaimedDaysPerYear * 14
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            topNavigationRow
                .padding(.horizontal, 20)
                .padding(.top, 14)

            Spacer(minLength: 16)

            Group {
                switch step {
                case 0:
                    signalWelcomeStep
                case 1:
                    feedTimeStep
                case 2:
                    projectionStep
                default:
                    selectFeedsStep
                }
            }
            .padding(.horizontal, 20)
            .transition(.opacity)

            Spacer(minLength: 20)

            bottomActionArea
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
        }
        .background(TunnelTheme.canvas.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: step)
    }

    // MARK: - Top Navigation
    @ViewBuilder
    private var topNavigationRow: some View {
        if step == 0 {
            HStack {
                Spacer()
                Button("Skip") {
                    onComplete()
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(TunnelTheme.inkSecondary)
                .buttonStyle(.plain)
            }
        } else {
            HStack {
                Button {
                    step = max(0, step - 1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(TunnelTheme.inkSecondary)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.plain)

                Spacer()

                apertureMiniRing

                Spacer()

                Text("\(step) / 3")
                    .font(TunnelTypography.telemetryMeta)
                    .monospacedDigit()
                    .foregroundStyle(TunnelTheme.inkTertiary)
            }
        }
    }

    private var apertureMiniRing: some View {
        ZStack {
            Image("TunnelAperture")
                .resizable()
                .scaledToFill()
                .frame(width: 32, height: 32)
                .clipShape(Circle())
            Circle()
                .trim(from: 0, to: Double(step) / 3.0)
                .stroke(TunnelTheme.signal, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 36, height: 36)
        }
    }

    // MARK: - Step 0: Keep the signal. Cut the feed.
    private var signalWelcomeStep: some View {
        VStack(spacing: 18) {
            ZStack {
                Image("TunnelAperture")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 96)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(TunnelTheme.hairline, lineWidth: 1)
                    )

                Circle()
                    .trim(from: 0, to: 0.28)
                    .stroke(TunnelTheme.signal, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(165))
                    .frame(width: 108, height: 108)
            }
            .padding(.bottom, 6)

            Text("INTENT-GATED BROWSER")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(TunnelTheme.aligned)

            Text("Keep the signal.\nCut the feed.")
                .font(.system(size: 30, weight: .bold))
                .multilineTextAlignment(.center)
                .foregroundStyle(TunnelTheme.inkPrimary)

            Text("Declare what you need before opening YouTube, IG, Reddit, or X. Tunnel strips the rest.")
                .font(TunnelTypography.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(TunnelTheme.inkSecondary)
                .padding(.horizontal, 12)
        }
    }

    // MARK: - Step 1: Daily Feed Time
    private var feedTimeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("How much time goes\nto feeds each day?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(TunnelTheme.inkPrimary)

                Text("Includes YouTube, Reels, Reddit, and X.")
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }

            VStack(spacing: 10) {
                ForEach(FeedTimeTier.allCases) { tier in
                    let selected = selectedFeedTier == tier
                    Button {
                        selectedFeedTier = tier
                    } label: {
                        HStack {
                            Text(tier.rawValue)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(TunnelTheme.inkPrimary)

                            Spacer()

                            Text(tier.shortBadge)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(selected ? TunnelTheme.signal : TunnelTheme.inkTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 16)
                        .tunnelHairlineCard(
                            cornerRadius: 14,
                            background: selected ? TunnelTheme.signalTint.opacity(0.6) : TunnelTheme.surface,
                            borderColor: selected ? TunnelTheme.signal : TunnelTheme.hairline
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Step 2: Annual Projection
    private var projectionStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("ANNUAL PROJECTION")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(TunnelTheme.aligned)

                (
                    Text("\(selectedFeedTier.reclaimedDaysPerYear) days ")
                        .foregroundColor(TunnelTheme.signal)
                    + Text("reclaimed this year.")
                        .foregroundColor(TunnelTheme.inkPrimary)
                )
                .font(.system(size: 28, weight: .bold))

                Text("Cutting algorithmic feeds gives you back \(selectedFeedTier.reclaimedHoursPerYear) hours of deep focus.")
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("WITHOUT TUNNEL")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                        Spacer()
                        Text(selectedFeedTier.dailyLabel)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkSecondary)
                    }

                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(TunnelTheme.surfaceRecessed)
                        .frame(height: 8)
                }

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("WITH TUNNEL")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.inkTertiary)
                        Spacer()
                        Text("45m / day")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(TunnelTheme.aligned)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(TunnelTheme.surfaceRecessed)
                                .frame(height: 8)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(TunnelTheme.aligned)
                                .frame(width: geo.size.width * 0.24, height: 8)
                        }
                    }
                    .frame(height: 8)
                }
            }
            .padding(16)
            .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
        }
    }

    // MARK: - Step 3: Select Feeds
    private var selectFeedsStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Which feeds pull\nyou off-topic?")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(TunnelTheme.inkPrimary)

                Text("Tunnel strips Shorts, Reels, and autoplay on selected apps.")
                    .font(TunnelTypography.body)
                    .foregroundStyle(TunnelTheme.inkSecondary)
            }

            VStack(spacing: 0) {
                ForEach(Array(TunnelPlatform.allCases.enumerated()), id: \.element.id) { index, platform in
                    let isSelected = selectedPlatforms.contains(platform)
                    Button {
                        if isSelected && selectedPlatforms.count > 1 {
                            selectedPlatforms.remove(platform)
                        } else {
                            selectedPlatforms.insert(platform)
                        }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(platform.displayName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(TunnelTheme.inkPrimary)
                                Text(platform.strippedElementsSummary)
                                    .font(.caption)
                                    .foregroundStyle(TunnelTheme.inkSecondary)
                            }

                            Spacer()

                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 18, weight: .medium))
                                .foregroundStyle(isSelected ? TunnelTheme.signal : TunnelTheme.inkTertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)

                    if index < TunnelPlatform.allCases.count - 1 {
                        Divider()
                            .overlay(TunnelTheme.hairline)
                            .padding(.leading, 16)
                    }
                }
            }
            .tunnelHairlineCard(cornerRadius: 16, background: TunnelTheme.surface)
        }
    }

    // MARK: - Bottom CTA & Step Dots
    private var bottomActionArea: some View {
        VStack(spacing: 16) {
            if step == 0 {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(TunnelTheme.signal)
                        .frame(width: 20, height: 5)
                    Circle()
                        .fill(TunnelTheme.inkTertiary.opacity(0.4))
                        .frame(width: 5, height: 5)
                }
            }

            Button {
                if step < 3 {
                    step += 1
                } else {
                    onComplete()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(primaryButtonTitle)
                        .font(.subheadline.weight(.semibold))
                    if step < 3 {
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(TunnelTheme.signal)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var primaryButtonTitle: String {
        switch step {
        case 0, 1: return "Continue"
        case 2: return "Lock My Focus"
        default: return "Activate Optical Filter"
        }
    }
}
