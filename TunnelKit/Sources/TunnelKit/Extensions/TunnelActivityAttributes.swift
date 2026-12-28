#if canImport(ActivityKit) && os(iOS)
import ActivityKit
import Foundation

public struct TunnelLiveActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var remainingSeconds: Int
        public var blockedCount: Int
        public var alignmentState: String
        public var currentHost: String

        public init(
            remainingSeconds: Int,
            blockedCount: Int,
            alignmentState: String,
            currentHost: String
        ) {
            self.remainingSeconds = remainingSeconds
            self.blockedCount = blockedCount
            self.alignmentState = alignmentState
            self.currentHost = currentHost
        }
    }

    public var platformName: String
    public var declaredIntent: String
    public var targetEndDate: Date

    public init(
        platformName: String,
        declaredIntent: String,
        targetEndDate: Date
    ) {
        self.platformName = platformName
        self.declaredIntent = declaredIntent
        self.targetEndDate = targetEndDate
    }
}
#endif
