import Foundation
import os.log
import SafariServices
import TunnelKit

final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let request = context.inputItems.first as? NSExtensionItem
        let message = request?.userInfo?[SFExtensionMessageKey] as? [String: Any]
        let action = message?["action"] as? String ?? "status"

        var payload: [String: Any] = [
            "filterActive": true,
            "supportedPlatforms": TunnelPlatform.allCases.map(\.rawValue)
        ]

        if action == "status", let active = TunnelSharedState.loadActiveSession(), active.isActive {
            payload["activeIntent"] = active.declaredIntent
            payload["activePlatform"] = active.platformRawValue
            payload["blockedCount"] = active.blockedCount
        }

        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: payload]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}
