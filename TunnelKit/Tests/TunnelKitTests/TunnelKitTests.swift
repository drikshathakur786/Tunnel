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

    func testIntentClassifierBlocksDriftAndAllowsAlignedContent() async {
        let aligned = IntentClassificationRequest(
            declaredIntent: "Swift Concurrency actors",
            pageURL: "https://m.youtube.com/watch?v=sw6",
            pageTitle: "Swift 6 Actors and Data Isolation Explained"
        )
        let alignedResult = await IntentClassifierService.shared.classify(aligned)
        XCTAssertTrue(alignedResult.isAligned)
        XCTAssertGreaterThanOrEqual(alignedResult.confidence, 0.7)

        let drift = IntentClassificationRequest(
            declaredIntent: "Swift Concurrency actors",
            pageURL: "https://m.youtube.com/watch?v=fun",
            pageTitle: "Top 10 Funny Cricket Moments 2026"
        )
        let driftResult = await IntentClassifierService.shared.classify(drift)
        XCTAssertFalse(driftResult.isAligned)
        XCTAssertGreaterThanOrEqual(driftResult.confidence, 0.8)
    }

    func testShouldEvaluateContentSkipsNeutralSearchAndInboxPages() {
        XCTAssertFalse(IntentClassifierService.shouldEvaluateContent(
            urlString: "https://m.youtube.com/results?search_query=swift",
            title: "swift - YouTube"
        ))
        XCTAssertFalse(IntentClassifierService.shouldEvaluateContent(
            urlString: "https://www.instagram.com/direct/inbox/",
            title: "Inbox • Chats"
        ))
        XCTAssertTrue(IntentClassifierService.shouldEvaluateContent(
            urlString: "https://m.youtube.com/watch?v=abc123",
            title: "Swift 6 Actors Explained"
        ))
    }

    func testTranscriptNotesServiceEncodesAndDecodesFlashcards() async {
        let sessionID = UUID()
        let payload = await TranscriptNotesService.shared.generateStudyNotePayload(
            sessionID: sessionID,
            declaredIntent: "PostgreSQL indexing",
            visitedTitle: "B-Tree vs GIN Indexes",
            visitedURL: "https://m.youtube.com/watch?v=pg",
            platform: .youtube
        )
        XCTAssertEqual(payload.sessionID, sessionID)
        XCTAssertTrue(payload.takeawaysMarkdown.contains("PostgreSQL indexing"))
        let cards = TranscriptNotesService.decodeFlashcards(from: payload.flashcardsJSON)
        XCTAssertEqual(cards.count, 2)
    }

    func testSharedStateHandoffRoundTripAndDeepLinkParsing() {
        let suite = "group.com.driksha.tunnel.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let req = TunnelHandoffRequest(
            platformRawValue: "reddit",
            intent: "WKWebView cache",
            durationMinutes: 45,
            source: "shortcut"
        )
        TunnelSharedState.saveHandoff(req, defaults: defaults)
        let consumed = TunnelSharedState.consumeHandoff(defaults: defaults)
        XCTAssertEqual(consumed, req)
        XCTAssertNil(TunnelSharedState.consumeHandoff(defaults: defaults))

        let parsed = TunnelSharedState.parseDeepLink(
            URL(string: "tunnel://open?platform=youtube&intent=Swift%20Actors&duration=10")!
        )
        XCTAssertEqual(parsed?.platform, .youtube)
        XCTAssertEqual(parsed?.intent, "Swift Actors")
        XCTAssertEqual(parsed?.durationPreset, .tenMinutes)
    }

    func testAuthServiceSignUpSignInUpdateAndSignOut() async throws {
        let suite = "group.com.driksha.tunnel.authtest.\(UUID().uuidString)"
        let keychainService = "com.driksha.tunnel.authtest.\(UUID().uuidString)"
        defer {
            UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite)
            TunnelKeychainStore.clearSession(service: keychainService)
        }

        let auth = TunnelAuthService(
            keychainService: keychainService,
            defaultsSuiteName: suite,
            cloudConfigProvider: { nil }
        )

        let created = try await auth.signUp(
            displayName: "Driksha Thakur",
            email: "Driksha@Example.com",
            password: "focus123",
            confirmPassword: "focus123"
        )
        XCTAssertEqual(created.email, "driksha@example.com")
        XCTAssertEqual(created.initials, "DT")
        XCTAssertEqual(created.mode, .local)

        let updated = try await auth.updateDisplayName("Driksha T.")
        XCTAssertEqual(updated?.displayName, "Driksha T.")

        await auth.signOut()
        let cleared = await auth.currentSession()
        XCTAssertNil(cleared)

        let signedIn = try await auth.signIn(email: "driksha@example.com", password: "focus123")
        XCTAssertEqual(signedIn.displayName, "Driksha T.")
    }

    func testBuddyKeyServiceGeneratesVerifiesAndExpiresCorrectly() async throws {
        let suite = "group.com.driksha.tunnel.buddytest.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let service = TunnelBuddyKeyService(defaultsSuiteName: suite)

        do {
            _ = try await service.requestUnlockCode(session: nil, buddyEmail: "not-an-email", reason: "Emergency")
            XCTFail("Expected invalidBuddyEmail")
        } catch let error as TunnelBuddyKeyError {
            XCTAssertEqual(error, .invalidBuddyEmail)
        }

        let created = try await service.requestUnlockCode(
            session: nil,
            buddyEmail: "friend@tunnel.app",
            reason: "Need to check urgent message"
        )
        XCTAssertEqual(created.approval_code.count, 6)

        let incoming = await service.fetchIncomingRequests(forEmail: "friend@tunnel.app", session: nil)
        XCTAssertEqual(incoming.count, 1)
        XCTAssertEqual(incoming.first?.approval_code, created.approval_code)

        do {
            _ = try await service.verifyUnlockCode(requestID: created.id, enteredCode: "000000", session: nil)
            if created.approval_code != "000000" {
                XCTFail("Expected codeMismatch")
            }
        } catch let error as TunnelBuddyKeyError {
            XCTAssertEqual(error, .codeMismatch)
        }

        let unlocked = try await service.verifyUnlockCode(
            requestID: created.id,
            enteredCode: created.approval_code,
            session: nil
        )
        XCTAssertTrue(unlocked)

        let afterApprove = await service.fetchIncomingRequests(forEmail: "friend@tunnel.app", session: nil)
        XCTAssertEqual(afterApprove.count, 0)
    }
}
