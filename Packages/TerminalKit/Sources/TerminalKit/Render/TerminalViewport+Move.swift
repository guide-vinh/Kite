import CoreKit

/// The scrollback keys on the viewport (KX-03): ⌘PgUp / ⌘PgDn page by one screen less
/// `TerminalKitLimits.scrollbackPageOverlapLines`, ⌘Home goes to the oldest line, ⌘End back to live. Clamped like any
/// scroll, so on the alternate screen (no scrollback) nothing moves.
extension TerminalViewport {
    /// The lines one page moves on a screen of `rows` rows: the screen less the overlap, at least one line. The
    /// SwiftTerm engine pages by the same count.
    static func pageLines(rows: Int) -> Int {
        max(rows - TerminalKitLimits.scrollbackPageOverlapLines, 1)
    }

    /// Moves the view; true when the offset changed.
    @discardableResult
    mutating func move(_ move: TerminalScrollbackMove) -> Bool {
        let page = Self.pageLines(rows: lines.rows)
        return switch move {
        case .pageUp: scroll(by: page)
        case .pageDown: scroll(by: -page)
        case .top: scroll(by: lines.scrollbackCount)
        case .bottom: scrollToBottom()
        }
    }
}
