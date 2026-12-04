import SwiftUI
import Testing
@testable import AIUXElements

@Suite struct AIEFontsTests {
    private let family = AIEFontFamily("Face-Regular", semibold: "Face-SemiBold")

    @Test func usesTheFileForAWeight() {
        let face = family.face(for: .semibold)
        #expect(face.name == "Face-SemiBold")
        #expect(face.synthesize == nil)
    }

    @Test func synthesizesAWeightWithNoFile() {
        let medium = family.face(for: .medium)
        #expect(medium.name == "Face-Regular")
        #expect(medium.synthesize == .medium)
        // The nearest heavier file stands in before synthesis does.
        #expect(family.face(for: .bold).name == "Face-SemiBold")
    }

    @Test func headingsFallBackToTheTextFamily() {
        let fonts = AIEFonts(sans: AIEFontFamily("Sans"))
        #expect(fonts.family(for: .xl, monospaced: false)?.regular == "Sans")
        #expect(fonts.family(for: .base, monospaced: true) == nil)
        let styled = AIEFonts(sans: AIEFontFamily("Sans"), heading: AIEFontFamily("Serif"), mono: AIEFontFamily("Mono"))
        #expect(styled.family(for: .xl2, monospaced: false)?.regular == "Serif")
        #expect(styled.family(for: .sm, monospaced: false)?.regular == "Sans")
        #expect(styled.family(for: .xl, monospaced: true)?.regular == "Mono")
    }
}
