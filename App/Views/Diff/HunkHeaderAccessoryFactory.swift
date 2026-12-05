import AppKit
import EditorKit
import SwiftUI

/// Makes a diff tab's hunk header accessories (`DiffViewHandle.hunkAccessories`) in the view's palette, text size and
/// language. The chips' two widths are measured once here, not per hunk.
@MainActor
struct HunkHeaderAccessoryFactory {
    let actions: [GitHunkAction]
    let count: Int
    let palette: Palette
    let scale: UIScale
    let locale: Locale
    let perform: @MainActor (GitHunkAction, Int) -> Void

    func make() -> DiffHunkAccessoryFactory? {
        guard !actions.isEmpty else {
            return nil
        }
        let full = width(compact: false)
        let compact = width(compact: true)
        return { index in
            HunkHeaderAccessory(
                content: { isCompact in content(index: index, isCompact: isCompact) },
                fullWidth: full, compactWidth: compact
            )
        }
    }

    private func content(index: Int, isCompact: Bool) -> AnyView {
        AnyView(
            HunkHeaderChips(actions: actions, index: index, count: count, isCompact: isCompact) { action in
                perform(action, index)
            }
            .environment(\.palette, palette)
            .environment(\.uiScale, scale)
            .environment(\.locale, locale)
        )
    }

    private func width(compact: Bool) -> CGFloat {
        ceil(NSHostingView(rootView: content(index: 0, isCompact: compact)).fittingSize.width)
    }
}
