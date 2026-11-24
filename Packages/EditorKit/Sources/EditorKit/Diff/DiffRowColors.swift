import CoreKit

/// Which colours each kind of row uses.
enum DiffRowColors {
    private static let plus = "+"
    private static let minus = "\u{2212}"

    /// The row's full-width band; `nil` for context.
    static func band(of kind: DiffRow.Kind, colors: DiffPalette) -> TerminalColor? {
        switch kind {
        case .added: colors.addedBackground
        case .removed: colors.removedBackground
        case .hunk: colors.hunkBackground
        case .filler: colors.filler
        case .context: nil
        case .conflictMarker: colors.conflict.markerBackground
        case .conflictOurs: colors.conflict.oursBackground
        case .conflictTheirs: colors.conflict.theirsBackground
        }
    }

    static func emphasis(of kind: DiffRow.Kind, colors: DiffPalette) -> TerminalColor? {
        switch kind {
        case .added: colors.addedEmphasis
        case .removed: colors.removedEmphasis
        default: nil
        }
    }

    /// The row's leading bar; `nil` when clear.
    static func bar(of kind: DiffRow.Kind, colors: DiffPalette) -> TerminalColor? {
        switch kind {
        case .added: colors.gutterAdded
        case .removed: colors.gutterRemoved
        case .conflictMarker: colors.conflict.markerBar
        case .conflictOurs: colors.conflict.oursBar
        case .conflictTheirs: colors.conflict.theirsBar
        case .hunk, .filler, .context: nil
        }
    }

    /// The sign column: `+` / `−` for a change. A conflict row has none: its band and bar tell the side, and the
    /// marker lines name it.
    static func sign(of kind: DiffRow.Kind, colors: DiffPalette) -> (text: String, color: TerminalColor)? {
        switch kind {
        case .added: (plus, colors.addedText)
        case .removed: (minus, colors.removedText)
        default: nil
        }
    }
}
