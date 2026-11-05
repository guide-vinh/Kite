import TerminalCore

/// A box-drawing or block-element cell found while drawing a row's text, drawn as paths afterwards.
struct TerminalBoxCell: Sendable, Equatable {
    let column: Int
    let span: Int
    let shape: TerminalBoxShape
    let color: TerminalRGB
}
