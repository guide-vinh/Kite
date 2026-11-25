import Foundation

/// The texts 43.9 reads in either UI language, from `ProjectRail.xcstrings`, `Terminal.xcstrings` and TerminalKit's
/// catalog (keys named per line). The rail tile's tooltip lists one line per state (`ProjectRailGlyph.tileHelp`).
public struct T43RailTexts: Sendable, Equatable {
    /// `projectRail.label`: the rail group.
    public let rail: String
    /// TerminalKit `terminal.accessibility.label`: the Kite terminal's text area.
    public let terminal: String
    /// `terminal.terminate.confirm`: the Terminate / Cancel question's button.
    public let terminate: String
    /// `projectRail.accessibility.bell`: the tile value's part while its bell mark shows.
    public let bellValue: String
    /// `projectRail.help.bell`: the tooltip line of the bell.
    public let bellHelp: String
    private let language: UILanguage

    public init(_ language: UILanguage) {
        self.language = language
        switch language {
        case .english:
            rail = "Projects"
            terminal = "Terminal"
            terminate = "Terminate"
            bellValue = "terminal bell rang"
            bellHelp = "Terminal bell rang"
        case .vietnamese:
            rail = "Dự án"
            terminal = "Cửa sổ dòng lệnh"
            terminate = "Kết thúc"
            bellValue = "chuông terminal đã reo"
            bellHelp = "Chuông terminal đã reo"
        }
    }

    /// `projectRail.status.changes`: the tooltip line of the dirty dot ("1 uncommitted change").
    public func changesHelp(_ count: Int) -> String {
        switch language {
        case .english: count == 1 ? "1 uncommitted change" : "\(count) uncommitted changes"
        case .vietnamese: "\(count) thay đổi chưa commit"
        }
    }

    /// The lines a collapsed tile's tooltip must hold, in glyph order (dirty before bell).
    public func expectedHelpLines(changes: Int) -> [String] {
        [changesHelp(changes), bellHelp]
    }

    /// Whether `help` has every expected line, in order (other lines, e.g. "Terminal running", may sit between).
    public static func helpHasLines(_ help: String?, _ expected: [String]) -> Bool {
        var lines = (help ?? "").components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }[...]
        for line in expected {
            guard let index = lines.firstIndex(of: line) else { return false }
            lines = lines[lines.index(after: index)...]
        }
        return true
    }
}
