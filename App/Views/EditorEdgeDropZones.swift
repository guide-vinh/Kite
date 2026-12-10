import SwiftUI

/// The editor area's edge drop zones during a tab drag (SPLIT): a strip at each side
/// (`Layout.editorEdgeDropZoneFraction`
/// of the width, at least `editorEdgeDropZoneMinWidth`), the middle left to the content. While the dragged tab hovers
/// one, the place it would go is highlighted: the half of the area that opens (unsplit), or that side's pane (split).
/// Shown only while a drag is in flight (`TabStripDragState.isDragging`), so it never takes a click.
struct EditorEdgeDropZones: View {
    let handler: TabStripDragHandler
    /// Whether the area is split, and the primary pane's width then (the highlight covers that side's pane).
    let isSplit: Bool
    let primaryWidth: CGFloat
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let zone = max(scale.length(Layout.editorEdgeDropZoneMinWidth), width * Layout.editorEdgeDropZoneFraction)
            ZStack(alignment: .topLeading) {
                if let edge = handler.state.edgeTarget {
                    highlight(frame: frame(of: edge, width: width, height: proxy.size.height))
                }
                HStack(spacing: 0) {
                    dropZone(.primary).frame(width: zone)
                    Spacer(minLength: 0)
                    dropZone(.secondary).frame(width: zone)
                }
            }
        }
        .accessibilityHidden(true) // A pointer-only aid; the tab menu and ⌘\ split from the keyboard.
    }

    private func dropZone(_ pane: EditorPane) -> some View {
        Color.clear
            .contentShape(Rectangle())
            .onDrop(
                of: [TabStripDragItem.type],
                delegate: EditorEdgeDropDelegate(pane: pane, handler: handler, reduceMotion: reduceMotion)
            )
    }

    /// The highlighted place: the leading or trailing half (unsplit), or that side's pane (split).
    private func frame(of edge: EditorPane, width: CGFloat, height: CGFloat) -> CGRect {
        let split = isSplit ? primaryWidth : width / 2
        return edge == .primary
            ? CGRect(x: 0, y: 0, width: split, height: height)
            : CGRect(x: split, y: 0, width: width - split, height: height)
    }

    private func highlight(frame: CGRect) -> some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        return shape
            .fill(palette.accent.opacity(Layout.editorEdgeDropHighlightFillOpacity))
            .overlay(shape.strokeBorder(palette.accent, lineWidth: Layout.editorEdgeDropHighlightStroke))
            .padding(Layout.editorEdgeDropHighlightInset)
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
            .transition(.opacity)
    }
}
