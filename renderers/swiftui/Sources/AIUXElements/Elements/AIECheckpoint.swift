import SwiftUI

// MARK: - Presentation

/// Label and event for a checkpoint marker.
public struct AIECheckpointPresentation: Equatable, Sendable {
    public var id: String
    public var label: String

    public init(data: AIECheckpointData) {
        id = data.id
        label = data.label
    }

    /// Sent when the reader presses Restore.
    public var restoreEvent: AIEEvent {
        AIEEvent("aiux.checkpoint.restore", ["checkpointId": .string(id)])
    }
}

// MARK: - Data view

/// A saved point in the transcript: a separator with a Restore action.
///
///     AIECheckpointView(data: AIECheckpointData(id: "cp-01", label: "Before refactoring")) { event in
///         send(event)
///     }
public struct AIECheckpointView: View {
    private let data: AIECheckpointData
    private let onEvent: AIEEventHandler

    public init(data: AIECheckpointData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        let presentation = AIECheckpointPresentation(data: data)
        AIEMarker(presentation.label, variant: .separator, icon: .bookmark) {
            Button {
                onEvent(presentation.restoreEvent)
            } label: {
                Text("Restore")
            }
            .buttonStyle(.aie(.outline, size: .xs))
            // Pointer tooltip on platforms that have one.
            .help("Restore to this point")
        }
    }
}
