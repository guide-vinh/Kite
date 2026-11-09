extension TerminalInputHarness {
    /// Row 0 of the screen, one `Character` per cell, trailing blanks dropped.
    func screenLine() -> String {
        let terminal = view.getTerminal()
        let cells = (0 ..< terminal.cols).map { terminal.getCharacter(col: $0, row: 0) ?? " " }
        let screen = String(cells).replacingOccurrences(of: "\u{0}", with: " ")
        return String(screen.reversed().drop { $0 == " " }.reversed())
    }
}
