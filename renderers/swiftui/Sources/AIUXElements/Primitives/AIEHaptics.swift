import SwiftUI

public extension View {
    /// A light tap each time `trigger` changes. Change it when a message is sent.
    func aieSendHaptic<Trigger: Equatable>(trigger: Trigger) -> some View {
        sensoryFeedback(.impact(weight: .light), trigger: trigger)
    }

    /// A success tap each time `trigger` changes. Change it when an action is approved.
    func aieConfirmHaptic<Trigger: Equatable>(trigger: Trigger) -> some View {
        sensoryFeedback(.success, trigger: trigger)
    }
}
