import XCTest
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
}
