import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Swiss Optical Instrument design tokens for Tunnel ("Signal & Void").
/// Combines high-contrast hairline precision with restrained iOS 26 Liquid Glass HUD elements.
public enum TunnelTheme {
    // MARK: - Core Surfaces (Aligned to Design System)
    public static let canvas = dynamicColor(lightHex: 0xF7F6F2, darkHex: 0x0A0A0B)
    public static let surface = dynamicColor(lightHex: 0xFFFFFF, darkHex: 0x141416)
    public static let surfaceRecessed = dynamicColor(lightHex: 0xECEAE4, darkHex: 0x1C1C1F)

    // MARK: - Ink Hierarchy
    public static let inkPrimary = dynamicColor(lightHex: 0x121214, darkHex: 0xF4F4F6)
    public static let inkSecondary = dynamicColor(lightHex: 0x5C5C66, darkHex: 0x94949E)
    public static let inkTertiary = dynamicColor(lightHex: 0x8A8A94, darkHex: 0x6E6E77)

    // MARK: - Hairline Precision Strokes
    public static let hairline = dynamicColor(lightHex: 0xE2E0DA, darkHex: 0x242428)
    public static let hairlineStrong = dynamicColor(
        lightRGBA: (0.07, 0.07, 0.08, 0.16),
        darkRGBA: (1.0, 1.0, 1.0, 0.16)
    )

    // MARK: - Semantic Signals
    /// International Signal Vermilion (#FF4D1C) — reserved strictly for active focus lock, drift intercept, and primary CTA.
    public static let signal = Color(hex: 0xFF4D1C)
    public static let signalTint = dynamicColor(lightHex: 0xFFEBE6, darkHex: 0x2E150F)
    /// Muted Optical Emerald (#1F9D68) — reserved for aligned/on-topic telemetry and armed optical reticle.
    public static let aligned = Color(hex: 0x1F9D68)
    public static let alignedTint = dynamicColor(lightHex: 0xE6F6EE, darkHex: 0x0E291D)

    public static let cornerRadius: CGFloat = 14
    public static let compactCornerRadius: CGFloat = 10
    public static let hairlineWidth: CGFloat = 0.75

    // MARK: - Dynamic Color Builders
    public static func dynamicColor(lightHex: UInt32, darkHex: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(
            uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor(hex: darkHex)
                    : UIColor(hex: lightHex)
            }
        )
        #else
        return Color(hex: darkHex)
        #endif
    }

    public static func dynamicColor(
        lightRGBA: (Double, Double, Double, Double),
        darkRGBA: (Double, Double, Double, Double)
    ) -> Color {
        #if canImport(UIKit)
        return Color(
            uiColor: UIColor { traits in
                let c = traits.userInterfaceStyle == .dark ? darkRGBA : lightRGBA
                return UIColor(red: c.0, green: c.1, blue: c.2, alpha: c.3)
            }
        )
        #else
        return Color(red: darkRGBA.0, green: darkRGBA.1, blue: darkRGBA.2, opacity: darkRGBA.3)
        #endif
    }
}

public enum TunnelTypography {
    public static let displayTitle = Font.system(size: 28, weight: .bold, design: .default)
    public static let sectionHeader = Font.system(size: 12, weight: .semibold, design: .monospaced)
    public static let body = Font.system(size: 14, weight: .regular, design: .default)
    public static let bodyMedium = Font.system(size: 14, weight: .medium, design: .default)
    public static let telemetryLarge = Font.system(size: 32, weight: .medium, design: .monospaced)
    public static let telemetryTimer = Font.system(size: 15, weight: .semibold, design: .monospaced)
    public static let telemetryMeta = Font.system(size: 11, weight: .medium, design: .monospaced)
}

// MARK: - Reusable Instrument Modifiers
public struct TunnelHairlineCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let background: Color
    let borderColor: Color

    public func body(content: Content) -> some View {
        content
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: TunnelTheme.hairlineWidth)
            )
    }
}

public struct TunnelGlassModifier: ViewModifier {
    let cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
        } else {
            fallbackSurface(content)
        }
        #else
        fallbackSurface(content)
        #endif
    }

    private func fallbackSurface(_ content: Content) -> some View {
        content
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(TunnelTheme.hairlineStrong, lineWidth: TunnelTheme.hairlineWidth)
            )
    }
}

public extension View {
    func tunnelHairlineCard(
        cornerRadius: CGFloat = TunnelTheme.cornerRadius,
        background: Color = TunnelTheme.surface,
        borderColor: Color = TunnelTheme.hairline
    ) -> some View {
        modifier(
            TunnelHairlineCardModifier(
                cornerRadius: cornerRadius,
                background: background,
                borderColor: borderColor
            )
        )
    }

    /// Applies iOS 26 Liquid Glass with an ultraThinMaterial hairline fallback on iOS 18+.
    func tunnelGlass(cornerRadius: CGFloat = 24) -> some View {
        modifier(TunnelGlassModifier(cornerRadius: cornerRadius))
    }
}

// MARK: - Color Hex Initializers
public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: alpha)
    }
}
#endif
