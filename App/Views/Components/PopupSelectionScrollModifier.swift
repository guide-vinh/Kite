import SwiftUI

/// Keeps a popup list's selection in view, but never while the card is still scaling in: a selection made during the
/// animation is scrolled to when the card has settled. With no selection change there is no scroll, so opening a popup
/// does not move its list.
struct PopupSelectionScrollModifier<Selection: Equatable>: ViewModifier {
    let selection: Selection
    let scroll: (Selection) -> Void
    @Environment(\.popupHasSettled) private var hasSettled
    @State private var changedWhileAppearing = false

    func body(content: Content) -> some View {
        content
            .onChange(of: selection) { _, value in
                if hasSettled {
                    scroll(value)
                } else {
                    changedWhileAppearing = true
                }
            }
            .onChange(of: hasSettled) { _, settled in
                if settled, changedWhileAppearing {
                    changedWhileAppearing = false
                    scroll(selection)
                }
            }
    }
}

extension View {
    /// Calls `scroll` when `selection` changes, once the popup card around this view has settled.
    func popupSelectionScroll<Selection: Equatable>(
        following selection: Selection,
        scroll: @escaping (Selection) -> Void
    ) -> some View {
        modifier(PopupSelectionScrollModifier(selection: selection, scroll: scroll))
    }
}
