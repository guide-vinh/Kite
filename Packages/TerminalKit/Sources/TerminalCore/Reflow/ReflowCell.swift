import Foundation

/// One character taken out of a grid row or a scrollback line for reflow (brief T13): a narrow cell or a whole wide
/// character (its tail is implied, so a wide character can never be split), with its scalars, its style as a value
/// and its link as a `ReflowLinkKeys` key.
struct ReflowCell: Sendable {
    /// The single scalar, or the first scalar of `cluster`.
    var scalar: Unicode.Scalar
    /// Every scalar when the cell holds more than one (base + marks, or a ZWJ sequence); `nil` otherwise. A cluster
    /// moves with its cell, whole.
    var cluster: [Unicode.Scalar]?
    /// True for a wide character (two columns).
    var isWide: Bool
    var style: TerminalStyle
    /// The link: `ReflowLinkKeys.none`, a link id of the grid (> 0) or a scrollback link run (< 0).
    var linkKey: Int

    /// A space with the default style and no link.
    static let blank = ReflowCell(
        scalar: TerminalCell.blankScalar,
        cluster: nil,
        isWide: false,
        style: .default,
        linkKey: ReflowLinkKeys.none
    )

    /// The columns the character takes.
    var columns: Int {
        isWide ? UnicodeWidth.wide : UnicodeWidth.narrow
    }

    /// True for a narrow space with the default style and no link (what trimming drops from a line's end).
    var isDefaultBlank: Bool {
        !isWide && cluster == nil && scalar == TerminalCell.blankScalar && linkKey == ReflowLinkKeys.none
            && style == .default
    }
}
