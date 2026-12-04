import Foundation

/// The terminal rows (Supervisor, G1 engine flip): the checks a terminal pass (`--checks terminal`) runs, chosen
/// from each check's code. Every `L2.term.*` check, plus the C–O checks that run a terminal: C (AI Session stand-in
/// in a Kite tab), D (missing AI command, the new tab's shell answers), H (typing into a new tab), I (bell in a
/// tab), L (`sleep` in a terminal survives project switching), M (bell on the rail), N (Maximize Terminal), O (bell
/// while maximized). Left out of C–O: E, F, J, K (branch line, Amend, ⌘W in the commit field, appearance: editor and
/// sidebar only, no terminal is driven).
public extension CheckCatalog {
    /// `--checks terminal` selects exactly these.
    static let terminalGroup = "terminal"

    static let terminalRows = ["C", "D", "H", "I", "L", "M", "N", "O", "L2.term.pill", "L2.term.keys"]

    /// Named groups of `--checks` and their ids.
    static let groups = [terminalGroup: terminalRows, idleWindowGroup: idleWindowRows]

    /// `requested` with each group name replaced by its ids (first occurrence kept, order otherwise unchanged).
    static func expandingGroups(_ requested: [String]) -> [String] {
        var seen = Set<String>()
        return requested.flatMap { groups[$0] ?? [$0] }.filter { seen.insert($0).inserted }
    }
}
