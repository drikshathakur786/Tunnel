import Foundation
import SwiftData

public enum TunnelTab: String, CaseIterable, Identifiable, Sendable {
    case focus = "Focus"
    case notes = "Notes"
    case patterns = "Patterns"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .focus: return "scope"
        case .notes: return "doc.text"
        case .patterns: return "chart.bar.xaxis"
        }
    }
}

public enum TunnelPlatform: String, CaseIterable, Codable, Identifiable, Sendable {
    case youtube = "youtube"
    case instagram = "instagram"
    case reddit = "reddit"
    case x = "x"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .youtube: return "YouTube"
        case .instagram: return "Instagram"
        case .reddit: return "Reddit"
        case .x: return "X"
        }
    }

    public var entryURL: URL {
        switch self {
        case .youtube: return URL(string: "https://m.youtube.com/results?search_query=")!
        case .instagram: return URL(string: "https://www.instagram.com/direct/inbox/")!
        case .reddit: return URL(string: "https://www.reddit.com/search/")!
        case .x: return URL(string: "https://x.com/search")!
        }
    }

    public var allowedHosts: Set<String> {
        switch self {
        case .youtube: return ["youtube.com", "www.youtube.com", "m.youtube.com", "youtu.be"]
        case .instagram: return ["instagram.com", "www.instagram.com"]
        case .reddit: return ["reddit.com", "www.reddit.com", "old.reddit.com"]
        case .x: return ["x.com", "www.x.com", "twitter.com", "mobile.twitter.com"]
        }
    }

    public var strippedElementsSummary: String {
        switch self {
        case .youtube: return "Home Feed, Shorts, Autoplay, Suggested Sidebar"
        case .instagram: return "Home Feed, Reels, Explore"
        case .reddit: return "Popular Feed, Home Scroll"
        case .x: return "For You Timeline, Trending Explore"
        }
    }
}

public enum TunnelDurationPreset: Int, CaseIterable, Codable, Identifiable, Sendable {
    case tenMinutes = 10
    case twentyFiveMinutes = 25
    case fortyFiveMinutes = 45

    public var id: Int { rawValue }
    public var label: String { "\(rawValue)m" }
    public var seconds: Int { rawValue * 60 }
}

@Model
public final class TunnelSessionRecord {
    @Attribute(.unique) public var id: UUID
    public var platformRaw: String
    public var declaredIntent: String
    public var plannedDurationSeconds: Int
    public var elapsedSeconds: Int
    public var driftWarningsCount: Int
    public var startedAt: Date
    public var endedAt: Date?
    public var strictModeEnabled: Bool

    public init(
        id: UUID = UUID(),
        platform: TunnelPlatform,
        declaredIntent: String,
        plannedDurationSeconds: Int,
        elapsedSeconds: Int = 0,
        driftWarningsCount: Int = 0,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        strictModeEnabled: Bool = false
    ) {
        self.id = id
        self.platformRaw = platform.rawValue
        self.declaredIntent = declaredIntent
        self.plannedDurationSeconds = plannedDurationSeconds
        self.elapsedSeconds = elapsedSeconds
        self.driftWarningsCount = driftWarningsCount
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.strictModeEnabled = strictModeEnabled
    }

    public var platform: TunnelPlatform {
        TunnelPlatform(rawValue: platformRaw) ?? .youtube
    }
}

@Model
public final class TunnelStudyNote {
    @Attribute(.unique) public var id: UUID
    public var sessionID: UUID?
    public var sourceTitle: String
    public var sourceURLString: String
    public var takeawaysMarkdown: String
    public var flashcardsJSON: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        sessionID: UUID? = nil,
        sourceTitle: String,
        sourceURLString: String,
        takeawaysMarkdown: String,
        flashcardsJSON: String = "[]",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.sessionID = sessionID
        self.sourceTitle = sourceTitle
        self.sourceURLString = sourceURLString
        self.takeawaysMarkdown = takeawaysMarkdown
        self.flashcardsJSON = flashcardsJSON
        self.createdAt = createdAt
    }
}

public enum TunnelFormatter {
    public static func mmss(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
