import ManagedSettings
import ManagedSettingsUI
import UIKit

final class TunnelShieldConfigurationExtension: ShieldConfigurationDataSource {
    private func buildConfiguration(targetLabel: String?) -> ShieldConfiguration {
        let canvas = UIColor(red: 10 / 255, green: 10 / 255, blue: 11 / 255, alpha: 0.96)
        let primaryInk = UIColor.white
        let secondaryInk = UIColor(white: 0.70, alpha: 1.0)
        let vermilion = UIColor(red: 255 / 255, green: 77 / 255, blue: 28 / 255, alpha: 1.0)
        let icon = UIImage(systemName: "scope")

        let subject = targetLabel ?? "this app"
        return ShieldConfiguration(
            backgroundBlurStyle: .systemChromeMaterialDark,
            backgroundColor: canvas,
            icon: icon,
            title: ShieldConfiguration.Label(
                text: "Blocked by Tunnel",
                color: primaryInk
            ),
            subtitle: ShieldConfiguration.Label(
                text: "Open \(subject) in Tunnel Mode with a declared intent so algorithmic feeds stay out.",
                color: secondaryInk
            ),
            primaryButtonLabel: ShieldConfiguration.Label(
                text: "Open With Intent",
                color: .white
            ),
            primaryButtonBackgroundColor: vermilion,
            secondaryButtonLabel: ShieldConfiguration.Label(
                text: "Stay Focused",
                color: secondaryInk
            )
        )
    }

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        buildConfiguration(targetLabel: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        buildConfiguration(targetLabel: application.localizedDisplayName ?? category.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        buildConfiguration(targetLabel: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        buildConfiguration(targetLabel: webDomain.domain ?? category.localizedDisplayName)
    }
}
