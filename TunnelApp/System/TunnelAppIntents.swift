import AppIntents
import Foundation
import TunnelKit

extension Notification.Name {
    static let tunnelHandoffRequested = Notification.Name("com.driksha.tunnel.handoffRequested")
}

enum TunnelPlatformOption: String, AppEnum {
    case youtube
    case instagram
    case reddit
    case x

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Platform")
    }

    static var caseDisplayRepresentations: [TunnelPlatformOption: DisplayRepresentation] {
        [
            .youtube: "YouTube",
            .instagram: "Instagram",
            .reddit: "Reddit",
            .x: "X"
        ]
    }
}

struct OpenInTunnelIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Platform in Tunnel"
    static let description = IntentDescription(
        "Opens YouTube, Instagram, Reddit, or X inside Tunnel Mode after stating a clear focus intent."
    )
    static let openAppWhenRun: Bool = true

    @Parameter(title: "Platform", default: .youtube)
    var platform: TunnelPlatformOption

    @Parameter(title: "Declared Intent", default: "Focused research")
    var intent: String

    @Parameter(title: "Duration (Minutes)", default: 25)
    var durationMinutes: Int

    @MainActor
    func perform() async throws -> some IntentResult {
        let request = TunnelHandoffRequest(
            platformRawValue: platform.rawValue,
            intent: intent,
            durationMinutes: durationMinutes,
            source: "app_intent"
        )
        TunnelSharedState.saveHandoff(request)
        NotificationCenter.default.post(name: .tunnelHandoffRequested, object: nil)
        return .result()
    }
}

struct TunnelShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenInTunnelIntent(),
            phrases: [
                "Open \(\.$platform) in \(.applicationName)",
                "Start focus session in \(.applicationName)"
            ],
            shortTitle: "Open in Tunnel",
            systemImageName: "scope"
        )
    }
}
