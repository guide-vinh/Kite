import Foundation
import Observation

/// Whether one project window shows the sessions board's card (G3, form B prototype). The rows are the app-wide
/// `SessionsBoardViewModel`'s; this only holds the window's presented state. Esc or a click outside dismisses it.
@MainActor
@Observable
final class SessionsBoardCardViewModel {
    private(set) var isPresented = false

    func present() {
        isPresented = true
    }

    func dismiss() {
        isPresented = false
    }
}
