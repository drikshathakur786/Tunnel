import XCTest
import SwiftData
@testable import TunnelApp
import TunnelKit

final class TunnelAppTests: XCTestCase {
    func testTabConfigurationMatchesMinimalThreeTabShell() {
        XCTAssertEqual(TunnelTab.allCases.map(\.rawValue), ["Focus", "Notes", "Patterns"])
    }

    func testFormatterHandlesBoundaryValues() {
        XCTAssertEqual(TunnelFormatter.mmss(600), "10:00")
        XCTAssertEqual(TunnelFormatter.mmss(2700), "45:00")
    }

    @MainActor
    func testSessionViewModelStartBlockAndEndPersistsToSwiftData() throws {
        let container = try TunnelModelContainer.makeInMemoryForTesting()
        let context = container.mainContext

        let vm = TunnelSessionViewModel()
        XCTAssertFalse(vm.canStartSession)

        vm.selectedPlatform = .youtube
        vm.declaredIntent = "SwiftData migration tutorial"
        vm.durationPreset = .tenMinutes
        XCTAssertTrue(vm.canStartSession)

        vm.startSession(in: context)
        XCTAssertTrue(vm.isBrowserPresented)
        XCTAssertEqual(vm.remainingSeconds, 600)
        XCTAssertEqual(vm.activeTargetURL?.host, "m.youtube.com")

        vm.recordBlockedNavigation(reason: "Blocked YouTube Shorts", blockedPath: "m.youtube.com/shorts")
        XCTAssertEqual(vm.blockedCount, 1)
        XCTAssertEqual(vm.activeBlockedOverlayReason, "Blocked YouTube Shorts")
        XCTAssertEqual(vm.blockedURLPath, "m.youtube.com/shorts")

        vm.dismissBlockedOverlay()
        XCTAssertNil(vm.activeBlockedOverlayReason)

        vm.endSession(in: context)
        XCTAssertFalse(vm.isBrowserPresented)

        let saved = try context.fetch(FetchDescriptor<TunnelSessionRecord>())
        XCTAssertEqual(saved.count, 1)
        XCTAssertEqual(saved.first?.driftWarningsCount, 1)
        XCTAssertNotNil(saved.first?.endedAt)
    }

    @MainActor
    func testTelemetryUpdateTriggersAIDriftOverlayOnOffTopicWatch() async throws {
        let container = try TunnelModelContainer.makeInMemoryForTesting()
        let context = container.mainContext

        let offlineClassifier = IntentClassifierService(apiKeyProvider: { nil })
        let vm = TunnelSessionViewModel(classifier: offlineClassifier)
        vm.selectedPlatform = .youtube
        vm.declaredIntent = "Python FastAPI backend"
        vm.startSession(in: context)

        vm.updatePageTelemetry(
            urlString: "https://m.youtube.com/watch?v=snake",
            title: "Giant Python Snake Eats Crocodile Documentary"
        )

        for _ in 0..<20 where vm.alignmentBadge == .checking {
            try await Task.sleep(nanoseconds: 25_000_000)
        }

        XCTAssertEqual(vm.alignmentBadge, .drifted)
        XCTAssertEqual(vm.blockedCount, 1)
        XCTAssertEqual(vm.blockedItemTitle, "Giant Python Snake Eats Crocodile Documentary")
        XCTAssertNotNil(vm.activeBlockedOverlayReason)

        vm.endSession(in: context)
    }

    @MainActor
    func testApplyHandoffLaunchesRequestedPlatformAndIntent() throws {
        let container = try TunnelModelContainer.makeInMemoryForTesting()
        let context = container.mainContext

        let vm = TunnelSessionViewModel(classifier: IntentClassifierService(apiKeyProvider: { nil }))
        let request = TunnelHandoffRequest(
            platformRawValue: "reddit",
            intent: "SwiftData schema migration",
            durationMinutes: 45,
            source: "app_intent"
        )
        vm.applyHandoff(request, in: context)

        XCTAssertEqual(vm.selectedPlatform, .reddit)
        XCTAssertEqual(vm.durationPreset, .fortyFiveMinutes)
        XCTAssertEqual(vm.declaredIntent, "SwiftData schema migration")
        XCTAssertTrue(vm.isBrowserPresented)

        vm.endSession(in: context)
    }
}
