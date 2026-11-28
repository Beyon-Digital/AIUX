import Foundation
import Testing
@testable import AIUXElements

@Suite struct AIESimplePrimitivesTests {
    @Test func progressClampsToUnitInterval() {
        #expect(AIEProgress.normalized(-0.5) == 0)
        #expect(AIEProgress.normalized(0.25) == 0.25)
        #expect(AIEProgress.normalized(3) == 1)
        #expect(AIEProgress.normalized(.nan) == 0)
    }

    @Test func bubbleHasSevenVariants() {
        #expect(AIEBubbleVariant.allCases.count == 7)
    }

    @Test func markerAndBadgeVariantCounts() {
        #expect(AIEMarkerVariant.allCases.count == 3)
        #expect(AIEBadgeVariant.allCases.count == 2)
    }

    @Test func attachmentStatusFollowsState() {
        let base = AIEAttachmentData(id: "a", name: "spec.pdf")
        #expect(AIEAttachment.status(for: base) == nil)

        var uploading = base
        uploading.state = .uploading
        uploading.progress = 0.5
        #expect(AIEAttachment.status(for: uploading) == "Uploading 50%")

        var processing = base
        processing.state = .processing
        #expect(AIEAttachment.status(for: processing) == "Processing")

        var failed = base
        failed.state = .error
        #expect(AIEAttachment.status(for: failed) == "Upload failed")
        failed.errorText = "File is too large"
        #expect(AIEAttachment.status(for: failed) == "File is too large")
    }

    @Test func unknownAttachmentStateDecodesToIdle() throws {
        let state = try JSONDecoder().decode(AIEAttachmentState.self, from: Data("\"unknown\"".utf8))
        #expect(state == .idle)
    }
}
