import XCTest
import SwiftData
@testable import TunnelKit

final class TunnelKitTests: XCTestCase {
    func testPlatformEntryURLsAndAllowedHosts() {
        XCTAssertEqual(TunnelPlatform.youtube.displayName, "YouTube")
        XCTAssertEqual(TunnelPlatform.instagram.entryURL.absoluteString, "https://www.instagram.com/direct/inbox/")
        XCTAssertTrue(TunnelPlatform.youtube.allowedHosts.contains("m.youtube.com"))
        XCTAssertTrue(TunnelPlatform.x.allowedHosts.contains("x.com"))
    }

    func testDurationFormattingProducesTabularMMSS() {
        XCTAssertEqual(TunnelFormatter.mmss(0), "00:00")
        XCTAssertEqual(TunnelFormatter.mmss(65), "01:05")
        XCTAssertEqual(TunnelFormatter.mmss(1500), "25:00")
        XCTAssertEqual(TunnelFormatter.mmss(-12), "00:00")
    }

    @MainActor
    func testInMemorySwiftDataStoresSessionAndNote() throws {
        let container = try TunnelModelContainer.makeInMemoryForTesting()
        let context = container.mainContext

        let session = TunnelSessionRecord(
            platform: .youtube,
            declaredIntent: "Swift Concurrency actors deep dive",
            plannedDurationSeconds: TunnelDurationPreset.twentyFiveMinutes.seconds
        )
        context.insert(session)

        let note = TunnelStudyNote(
            sessionID: session.id,
            sourceTitle: "Understanding Swift 6 Actors",
            sourceURLString: "https://m.youtube.com/watch?v=example",
            takeawaysMarkdown: "- Actors protect mutable state with isolated access."
        )
        context.insert(note)
        try context.save()

        let sessions = try context.fetch(FetchDescriptor<TunnelSessionRecord>())
        let notes = try context.fetch(FetchDescriptor<TunnelStudyNote>())
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.platform, .youtube)
        XCTAssertEqual(notes.count, 1)
        XCTAssertEqual(notes.first?.sessionID, session.id)
    }

    func testUnconfiguredSecretsReturnNilSafely() {
        XCTAssertNil(AppSecrets.value(forKey: "NON_EXISTENT_TUNNEL_KEY"))
        XCTAssertFalse(AppSecrets.isCloudConfigured)
    }

    func testEntryURLRoutesDirectlyToIntentOrInbox() {
        let ytURL = TunnelWebRules.entryURL(for: .youtube, intent: "Swift Concurrency actors")
        XCTAssertEqual(ytURL.host, "m.youtube.com")
        XCTAssertEqual(ytURL.path, "/results")
        XCTAssertTrue(ytURL.absoluteString.contains("Swift%20Concurrency%20actors"))

        let igURL = TunnelWebRules.entryURL(for: .instagram, intent: "Check DMs")
        XCTAssertEqual(igURL.absoluteString, "https://www.instagram.com/direct/inbox/")
    }

    func testNavigationPolicyAllowsPurposefulPathsAndBlocksFeeds() {
        XCTAssertEqual(
            TunnelWebRules.evaluateNavigation(
                url: URL(string: "https://m.youtube.com/watch?v=dQw4w9WgXcQ")!,
                for: .youtube
            ),
            .allow
        )
        XCTAssertEqual(
            TunnelWebRules.evaluateNavigation(
                url: URL(string: "https://m.youtube.com/shorts/abc123")!,
                for: .youtube
            ),
            .block(reason: "Blocked YouTube Shorts")
        )
        XCTAssertEqual(
            TunnelWebRules.evaluateNavigation(
                url: URL(string: "https://m.youtube.com/")!,
                for: .youtube
            ),
            .block(reason: "Blocked YouTube Home Feed")
        )
        XCTAssertEqual(
            TunnelWebRules.evaluateNavigation(
                url: URL(string: "https://www.instagram.com/reels/xyz/")!,
                for: .instagram
            ),
            .block(reason: "Blocked Instagram Reels")
        )
        XCTAssertEqual(
            TunnelWebRules.evaluateNavigation(
                url: URL(string: "https://www.instagram.com/direct/inbox/")!,
                for: .instagram
            ),
            .allow
        )
    }

    func testContentRuleListJSONIsValidArrayForAllPlatforms() throws {
        for platform in TunnelPlatform.allCases {
            let json = TunnelWebRules.contentRuleListJSON(for: platform)
            let data = try XCTUnwrap(json.data(using: .utf8))
            let decoded = try JSONSerialization.jsonObject(with: data) as? [[String: Any]]
            XCTAssertNotNil(decoded)
            XCTAssertFalse(decoded?.isEmpty ?? true)
        }
    }
}
