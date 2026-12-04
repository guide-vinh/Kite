import SwiftUI

/// The line between the editor area's two panes (SPLIT): a hairline from the top of the tab bands to the bottom, with a
/// drag strip (`Layout.editorPaneDividerHitWidth`, the column-resize pointer where the system has it) below the bands,
/// so the title-bar row above keeps moving the window. A drag moves it live (`liveFraction`), clamped so both panes
/// keep
/// `Layout.editorPaneMinWidth`; the place is stored when the drag ends. VoiceOver adjusts it in
/// `Layout.editorPaneResizeStep` steps.
struct EditorPaneDivider: View {
    let tabs: EditorTabsViewModel
    /// The width the two panes share (without the divider).
    let areaWidth: CGFloat
    /// The tab bands' height (no drag strip there).
    let bandHeight: CGFloat
    /// The coordinate space of the panes' row (the drag's location is read in it).
    let space: String
    @Binding var liveFraction: Double?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        palette.separator
            .frame(width: Layout.hairlineWidth)
            .frame(maxHeight: .infinity)
            .overlay {
                Color.clear
                    .frame(width: Layout.editorPaneDividerHitWidth)
                    .contentShape(Rectangle())
                    .modifier(ColumnResizePointer())
                    .gesture(drag)
                    .padding(.top, bandHeight)
                    .accessibilityElement()
                    .accessibilityLabel(Text("editor.panes.divider", tableName: "Editor"))
                    .accessibilityAdjustableAction { direction in
                        let step = direction == .increment ? Layout.editorPaneResizeStep : -Layout.editorPaneResizeStep
                        tabs.setDividerFraction(clamped(tabs.panes.fraction + step))
                    }
            }
            .zIndex(1) // Its drag strip reaches over the panes' edges.
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named(space))
            .onChanged { value in
                liveFraction = clamped(areaWidth > 0 ? value.location.x / areaWidth : tabs.panes.fraction)
            }
            .onEnded { _ in
                if let liveFraction {
                    tabs.setDividerFraction(liveFraction)
                }
                liveFraction = nil
            }
    }

    /// `fraction` with both panes at least the minimum width in this area.
    private func clamped(_ fraction: Double) -> Double {
        var layout = tabs.panes
        layout.fraction = fraction
        let width = layout.primaryWidth(in: areaWidth, minimumPaneWidth: scale.length(Layout.editorPaneMinWidth))
        return areaWidth > 0 ? width / areaWidth : fraction
    }
}
