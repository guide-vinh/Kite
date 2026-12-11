/// Where a tab sat in the editor area (REOPENTAB): its pane and its position in that pane's strip.
struct EditorStripPlace: Equatable, Sendable {
    let pane: EditorPane
    let slot: Int
}
