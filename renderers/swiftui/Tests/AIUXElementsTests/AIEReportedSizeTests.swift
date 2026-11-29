import CoreGraphics
import XCTest
@testable import AIUXElements

final class AIEReportedSizeTests: XCTestCase {
    func testReportsANewSizeWithAWholeHeight() {
        var reported = AIEReportedSize()
        XCTAssertEqual(
            reported.report(CGSize(width: 320, height: 47.2)), CGSize(width: 320, height: 48))
    }

    func testDoesNotReportAnUnchangedSizeTwice() {
        var reported = AIEReportedSize()
        _ = reported.report(CGSize(width: 320, height: 47.2))
        XCTAssertNil(reported.report(CGSize(width: 320, height: 47.2)))
        // The same height once rounded.
        XCTAssertNil(reported.report(CGSize(width: 320, height: 47.9)))
    }

    func testReportsAChangedHeightOrWidth() {
        var reported = AIEReportedSize()
        _ = reported.report(CGSize(width: 320, height: 48))
        XCTAssertNotNil(reported.report(CGSize(width: 320, height: 96)))
        XCTAssertNotNil(reported.report(CGSize(width: 600, height: 96)))
        XCTAssertNotNil(reported.report(CGSize(width: 320, height: 48)))
    }

    func testIgnoresAHostWithoutAWidth() {
        var reported = AIEReportedSize()
        XCTAssertNil(reported.report(CGSize(width: 0, height: 48)))
        XCTAssertEqual(
            reported.report(CGSize(width: 320, height: 0)), CGSize(width: 320, height: 0))
    }
}
