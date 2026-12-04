/// One of the editor area's two side-by-side panes (SPLIT, ADR 2026-12-04 editor-split-panes): `primary` on the
/// leading side, `secondary` on the trailing side. Unsplit, every tab is in `primary`.
enum EditorPane: String, Sendable, Equatable, CaseIterable {
    case primary
    case secondary

    /// The pane on the other side.
    var other: Self {
        self == .primary ? .secondary : .primary
    }
}
