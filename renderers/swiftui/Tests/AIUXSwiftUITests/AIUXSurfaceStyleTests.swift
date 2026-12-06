import XCTest
@testable import AIUXSwiftUI

/// Hosts choose how surface cards and their buttons are drawn.
final class AIUXSurfaceStyleTests: XCTestCase {

    func testSurfacesStayBorderedUnlessTheHostAsks() {
        let theme = AIUXTheme.default
        XCTAssertEqual(theme.surfaceStyle, .bordered)
        XCTAssertEqual(theme.surfaceRadius, theme.radius.lg)
        XCTAssertFalse(theme.stacksSurfaceActions)
    }

    func testGlassSurfacesTakeTheGlassComposersShapeAndStackTheirActions() {
        var theme = AIUXTheme.default
        theme.surfaceStyle = .glass
        XCTAssertEqual(theme.surfaceRadius, 24)
        XCTAssertTrue(theme.stacksSurfaceActions)
    }

    func testStyleNamesMatchTheWire() {
        XCTAssertEqual(AIUXSurfaceStyle(rawValue: "bordered"), .bordered)
        XCTAssertEqual(AIUXSurfaceStyle(rawValue: "glass"), .glass)
        XCTAssertNil(AIUXSurfaceStyle(rawValue: "neon"))
    }

    func testASurfaceTheHostEmptiedHasNothingToDraw() throws {
        func node(_ json: String) throws -> AIUXSurfaceNode {
            try JSONDecoder().decode(AIUXSurfaceNode.self, from: Data(json.utf8))
        }
        XCTAssertTrue(try node(#"{"type":"surface","children":[]}"#).isBlank)
        XCTAssertFalse(try node(#"{"type":"surface","children":[{"type":"text","text":"x"}]}"#).isBlank)
        XCTAssertFalse(try node(#"{"type":"divider"}"#).isBlank)
    }
}
