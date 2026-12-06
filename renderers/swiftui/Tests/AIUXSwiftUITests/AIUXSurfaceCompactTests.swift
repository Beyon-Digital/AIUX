import SwiftUI
import XCTest
@testable import AIUXSwiftUI

/// `actions` nodes that set an alignment draw as one compact row, and `image`
/// nodes that set a size draw as a fixed square.
final class AIUXSurfaceCompactTests: XCTestCase {

    private func node(_ json: String) throws -> AIUXSurfaceNode {
        try JSONDecoder().decode(AIUXSurfaceNode.self, from: Data(json.utf8))
    }

    // MARK: - Wire

    func testAnImageSizeSurvivesDecodingAndEncoding() throws {
        let image = try node(#"{"type":"image","src":"https://x/a.png","size":"lg","radius":"full"}"#)
        guard case .image(_, _, let size, let layout) = image else { return XCTFail("not an image") }
        XCTAssertEqual(size, .lg)
        XCTAssertEqual(layout.radius, .full)
        let again = try JSONDecoder().decode(AIUXSurfaceNode.self, from: JSONEncoder().encode(image))
        XCTAssertEqual(again, image)
    }

    func testAnUnknownImageSizeIsIgnored() throws {
        let image = try node(#"{"type":"image","src":"https://x/a.png","size":"huge"}"#)
        guard case .image(_, _, let size, _) = image else { return XCTFail("not an image") }
        XCTAssertNil(size)
    }

    func testImageSizesInPoints() {
        XCTAssertEqual(AIUXIconSize.sm.imageSide, 32)
        XCTAssertEqual(AIUXIconSize.md.imageSide, 44)
        XCTAssertEqual(AIUXIconSize.lg.imageSide, 64)
    }

    // MARK: - Wrapping

    func testARowKeepsWhatFitsAndWrapsTheRest() {
        XCTAssertEqual(AIUXWrapRow.lines([40, 40, 40], spacing: 8, within: 200), [[0, 1, 2]])
        XCTAssertEqual(AIUXWrapRow.lines([40, 40, 40], spacing: 8, within: 100), [[0, 1], [2]])
        XCTAssertEqual(AIUXWrapRow.lines([300, 40], spacing: 8, within: 100), [[0], [1]])
        XCTAssertEqual(AIUXWrapRow.lines([], spacing: 8, within: 100), [])
    }

    #if os(macOS)
    // MARK: - Layout

    @MainActor
    private func size(of json: String, width: CGFloat = 320) throws -> CGSize {
        var theme = AIUXTheme.default
        theme.surfaceStyle = .glass
        let view = AIUXNodeView(node: try node(json))
            .environment(\.aiuxTheme, theme)
        return NSHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: width, height: 10_000))
    }

    private func actions(_ labels: [String], alignment: String? = nil) -> String {
        let buttons = labels.map {
            #"{"type":"button","label":"\#($0)","variant":"primary","action":{"id":"a"}}"#
        }.joined(separator: ",")
        let aligned = alignment.map { #""alignment":"\#($0)","# } ?? ""
        return #"{"type":"actions",\#(aligned)"children":[\#(buttons)]}"#
    }

    @MainActor
    func testActionsWithoutAnAlignmentStillStackOnGlass() throws {
        let one = try size(of: actions(["Yes"])).height
        let two = try size(of: actions(["Yes", "No"])).height
        XCTAssertGreaterThan(two, one * 1.4)
    }

    @MainActor
    func testActionsWithAnAlignmentShareOneCompactRow() throws {
        let one = try size(of: actions(["Yes"], alignment: "start")).height
        let two = try size(of: actions(["Yes", "No"], alignment: "start")).height
        XCTAssertEqual(two, one, accuracy: 0.5)
        XCTAssertLessThan(one, try size(of: actions(["Yes"])).height)
    }

    @MainActor
    func testActionsThatDoNotFitWrap() throws {
        let labels = ["Send the invitation", "View the profile"]
        let wide = try size(of: actions(labels, alignment: "start"), width: 600).height
        let narrow = try size(of: actions(labels, alignment: "start"), width: 180).height
        XCTAssertGreaterThan(narrow, wide * 1.6)
    }

    @MainActor
    func testAGhostButtonInARowKeepsAFullTouchTarget() throws {
        let row = #"{"type":"actions","alignment":"start","children":[{"type":"button","label":"No","variant":"ghost","action":{"id":"a"}}]}"#
        XCTAssertGreaterThanOrEqual(try size(of: row).height, 44)
    }

    // MARK: - Images

    /// A solid 40×10 PNG, as a data URI.
    private func wideImage() throws -> String {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 40, height: 10, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 10))
        let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(context.makeImage()))
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        return "data:image/png;base64," + png.base64EncodedString()
    }

    @MainActor
    func testASizedImageIsAFixedSquare() throws {
        let json = #"{"type":"image","src":"\#(try wideImage())","size":"md"}"#
        let fitted = try size(of: json)
        XCTAssertEqual(fitted.width, 44, accuracy: 0.5)
        XCTAssertEqual(fitted.height, 44, accuracy: 0.5)
    }

    @MainActor
    func testAnImageWithoutASizeKeepsItsShape() throws {
        let fitted = try size(of: #"{"type":"image","src":"\#(try wideImage())"}"#, width: 200)
        XCTAssertEqual(fitted.width, 200, accuracy: 1)
        XCTAssertEqual(fitted.height, 50, accuracy: 1)
    }

    @MainActor
    func testASizedImageThatCannotBeDrawnKeepsItsSquare() throws {
        for src in ["data:image/png;base64,AAAA", "file:///etc/hosts"] {
            let fitted = try size(of: #"{"type":"image","src":"\#(src)","size":"sm"}"#)
            XCTAssertEqual(fitted.width, 32, accuracy: 0.5, src)
            XCTAssertEqual(fitted.height, 32, accuracy: 0.5, src)
        }
    }

    @MainActor
    func testAFullRadiusMakesASizedImageACircle() throws {
        /// Opacity of a point just inside the square's top-left corner.
        func cornerAlpha(radius: String) throws -> CGFloat {
            let json = #"{"type":"image","src":"\#(try wideImage())","size":"lg","radius":"\#(radius)"}"#
            let renderer = ImageRenderer(content: AIUXNodeView(node: try node(json)))
            renderer.scale = 1
            let bitmap = NSBitmapImageRep(cgImage: try XCTUnwrap(renderer.cgImage))
            return try XCTUnwrap(bitmap.colorAt(x: 6, y: 6)).alphaComponent
        }
        XCTAssertEqual(try cornerAlpha(radius: "full"), 0, accuracy: 0.05)
        XCTAssertEqual(try cornerAlpha(radius: "sm"), 1, accuracy: 0.05)
    }
    #endif
}
