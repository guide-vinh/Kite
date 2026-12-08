import SwiftUI

/// An editor pane's column as a drop target of files (FR-PRJ-13): the tab strip and everything under it, with the pane
/// highlighted while files hover. A terminal tab's own area is left to the terminal, which inserts the path
/// (FR-TERM-45). The strip's area lies behind it, so the chips and the window's drag region stay as they are.
struct EditorPaneFileDrop: ViewModifier {
    let project: URL
    let pane: EditorPane
    let bandHeight: CGFloat
    let showsTerminal: Bool
    @State private var isStripHovered = false
    @State private var isContentHovered = false
    @Environment(\.droppedItems) private var droppedItems

    func body(content: Content) -> some View {
        content
            .background(alignment: .top) {
                FileOpenDropArea(onHover: { isStripHovered = $0 }, onDrop: open)
                    .frame(height: bandHeight)
                    .accessibilityHidden(true)
            }
            .overlay {
                if !showsTerminal {
                    FileOpenDropArea(onHover: { isContentHovered = $0 }, onDrop: open)
                        .padding(.top, bandHeight)
                        .accessibilityHidden(true)
                        .onDisappear { isContentHovered = false }
                }
            }
            .overlay(alignment: .top) {
                if isStripHovered || isContentHovered {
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
