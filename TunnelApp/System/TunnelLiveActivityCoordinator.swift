import ActivityKit
import Foundation
import TunnelKit

@MainActor
final class TunnelLiveActivityCoordinator {
    static let shared = TunnelLiveActivityCoordinator()

    private var currentActivity: Activity<TunnelLiveActivityAttributes>?
    private var targetEndDate: Date = Date()

    private init() {}

    func start(
        platformName: String,
        declaredIntent: String,
        durationSeconds: Int,
        currentHost: String
    ) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        targetEndDate = Date().addingTimeInterval(TimeInterval(durationSeconds))
        let attributes = TunnelLiveActivityAttributes(
            platformName: platformName,
            declaredIntent: declaredIntent,
            targetEndDate: targetEndDate
        )
        let state = TunnelLiveActivityAttributes.ContentState(
            remainingSeconds: durationSeconds,
            blockedCount: 0,
            alignmentState: "aligned",
            currentHost: currentHost
        )

        if let existing = currentActivity {
            Task {
                await existing.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
            }
        }

        do {
            currentActivity = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: targetEndDate),
                pushType: nil
            )
        } catch {
            // Silently ignore if Live Activities cannot be started in simulator/background
        }
    }

    func update(
        remainingSeconds: Int,
        blockedCount: Int,
        alignmentState: String,
        currentHost: String
    ) {
        guard let activity = currentActivity else { return }
        let state = TunnelLiveActivityAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            blockedCount: blockedCount,
            alignmentState: alignmentState,
            currentHost: currentHost
        )
        Task {
            await activity.update(ActivityContent(state: state, staleDate: targetEndDate))
        }
    }

    func end(blockedCount: Int, currentHost: String) {
        guard let activity = currentActivity else { return }
        currentActivity = nil
        let state = TunnelLiveActivityAttributes.ContentState(
            remainingSeconds: 0,
            blockedCount: blockedCount,
            alignmentState: "aligned",
            currentHost: currentHost
        )
        Task {
            await activity.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
        }
    }
}
