/// One entry of a project's closed tabs (REOPENTAB, `ClosedTabHistory`).
enum ClosedTab: Sendable {
    case editor(ClosedEditorTab)
    case terminal(ClosedTerminalTab)
}
