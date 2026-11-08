@testable import Kite
import SwiftUI

/// A popup list outside its card, with the card's environment under a test's control.
struct PopupSettleHost<Content: View>: View {
    let gate: PopupSettleGate
    let contentHeight: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        content
            .environment(\.popupHasSettled, gate.hasSettled)
            .environment(\.popupContentHeight, contentHeight)
    }
}
