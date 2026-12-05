import AppKit
import EditorKit
import Observation
import SwiftUI

/// The diff's hunk header accessory (`DiffHunkAccessory`) for one hunk: `HunkHeaderChips` in a hosting view, titled
/// or glyphs only as the column's layout says.
@MainActor
final class HunkHeaderAccessory: DiffHunkAccessory {
    /// What the chips read; the column flips it.
    @Observable
    @MainActor
    final class State {
        var isCompact = false
    }

    let view: NSView
    let fullWidth: CGFloat
    let compactWidth: CGFloat
    private let state = State()

    var isCompact: Bool {
        get { state.isCompact }
        set { state.isCompact = newValue }
    }

    init(content: @escaping @MainActor (Bool) -> AnyView, fullWidth: CGFloat, compactWidth: CGFloat) {
        self.fullWidth = fullWidth
        self.compactWidth = compactWidth
        view = NSHostingView(rootView: Root(state: state, content: content))
    }

    private struct Root: View {
        let state: State
        let content: @MainActor (Bool) -> AnyView

        var body: some View {
            content(state.isCompact)
        }
    }
}
