import SwiftUI
import XCTest
@testable import AIUXElements

final class AIECollapsibleTests: XCTestCase {
    func testDefaultMotionUsesTheTokens() {
        XCTAssertEqual(AIEMotionSettings.default.collapseOpen, AIEMotion.collapseOpen)
        XCTAssertEqual(AIEMotionSettings.default.collapseClose, AIEMotion.collapseClose)
        XCTAssertEqual(EnvironmentValues().aieMotion, .default)
    }

    func testReduceMotionForcesNone() {
        let custom = AIEMotionSettings(collapseOpen: 1, collapseClose: 2)
        XCTAssertEqual(custom.resolved(reduceMotion: false), custom)
        XCTAssertEqual(custom.resolved(reduceMotion: true), .none)
    }

    func testZeroDurationIsInstant() {
        XCTAssertNil(AIEMotionSettings.none.animation(opening: true))
        XCTAssertNil(AIEMotionSettings.none.animation(opening: false))
        let closeOnly = AIEMotionSettings(collapseOpen: 0, collapseClose: 0.1)
        XCTAssertNil(closeOnly.animation(opening: true))
        XCTAssertNotNil(closeOnly.animation(opening: false))
    }

    /// First appearance: closed takes no space, open has its full height at once.
    @MainActor
    func testFirstAppearanceHeight() {
        func height(open: Bool, keepMounted: Bool) -> CGFloat {
            let view = AIECollapsibleBody(isOpen: open, keepMounted: keepMounted) {
                Color.clear.frame(width: 100, height: 300)
            }
            return ImageRenderer(content: view.frame(width: 100).padding(.vertical, 1))
                .cgImage.map { CGFloat($0.height) - 2 } ?? -1
        }
        XCTAssertEqual(height(open: true, keepMounted: false), 300)
        XCTAssertEqual(height(open: false, keepMounted: false), 0)
        XCTAssertEqual(height(open: false, keepMounted: true), 0)
    }
}

final class AIEComposerStyleTests: XCTestCase {
    func testGlassNeedsAChatUnlessAskedFor() {
        XCTAssertTrue(AIEComposerStyle.automatic.usesGlass(inChat: true, available: true))
        XCTAssertFalse(AIEComposerStyle.automatic.usesGlass(inChat: false, available: true))
        XCTAssertTrue(AIEComposerStyle.glass.usesGlass(inChat: false, available: true))
        XCTAssertFalse(AIEComposerStyle.solid.usesGlass(inChat: true, available: true))
        XCTAssertEqual(EnvironmentValues().aieComposerStyle, .automatic)
    }

    func testOlderSystemsStaySolid() {
        for style in AIEComposerStyle.allCases {
            XCTAssertFalse(style.usesGlass(inChat: true, available: false))
        }
    }
}
