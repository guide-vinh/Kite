import SwiftUI

/// An editor pane's column as a drop target of files (FR-PRJ-15): the tab strip and everything under it, with the pane
/// highlighted while files hover. A terminal tab's own area is left to the terminal, which inserts the path
/// (FR-TERM-45). One area in front of it all: the editor's text view takes files itself, and so does the strip's
/// `onDrop`, which AppKit offers every kind of item, whatever types it names.
struct EditorPaneFileDrop: ViewModifier {
    let project: URL
    let pane: EditorPane
    let bandHeight: CGFloat
    let showsTerminal: Bool
    @State private var isHovered = false
    @Environment(\.droppedItems) private var droppedItems

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                FileOpenDropArea(onHover: { isHovered = $0 }, onDrop: open)
                    .frame(maxHeight: showsTerminal ? bandHeight : .infinity)
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .top) {
                if isHovered {
                    EditorDropHighlight()
                        .frame(maxHeight: showsTerminal ? bandHeight : .infinity)
                        .padding(.top, showsTerminal ? 0 : bandHeight)
                }
            }
    }

    private var open: (@MainActor ([URL]) -> Void)? {
        guard let droppedItems else { return nil }
        return { [project, pane] urls in
            Task { await droppedItems.open(urls, in: project, pane: pane) }
        }
    }
}
