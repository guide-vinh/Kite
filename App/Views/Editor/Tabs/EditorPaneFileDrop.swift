import SwiftUI

/// An editor pane's column as a drop target of files (FR-PRJ-15): the tab strip and everything under it. A terminal
/// tab's own area is left to the terminal, which inserts the path (FR-TERM-45). One area in front of it all: the
/// editor's text view takes files itself, and so does the strip's `onDrop`, which AppKit offers every kind of item,
/// whatever types it names. While a tab is dragged the area is gone: in front of the strips it kept the tab from their
/// `onDrop` (hosted run 48765560149, ADR 2026-12-14-no-file-drop-area-during-a-tab-drag). `isHovered` is true while
/// files hover; the column draws the highlight (`EditorPanesView`), and over a terminal tab this draws it on the strip.
struct EditorPaneFileDrop: ViewModifier {
    let project: URL
    let pane: EditorPane
    let bandHeight: CGFloat
    let showsTerminal: Bool
    /// Whether the area is there: `false` while a tab is dragged.
    let takesFiles: Bool
    @Binding var isHovered: Bool
    @Environment(\.droppedItems) private var droppedItems

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if takesFiles {
                    FileOpenDropArea(onHover: { isHovered = $0 }, onDrop: open)
                        .frame(maxHeight: showsTerminal ? bandHeight : .infinity)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .top) {
                if isHovered, showsTerminal {
                    EditorDropHighlight()
                        .frame(maxHeight: bandHeight)
                }
            }
            .onChange(of: takesFiles) { _, takes in
                if !takes {
                    isHovered = false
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
