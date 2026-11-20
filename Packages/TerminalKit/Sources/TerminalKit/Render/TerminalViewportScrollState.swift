import TerminalCore

/// Viewport scrolls not yet drawn (brief KX-07): wheel, key and knob scrolls move the viewport's offset at once, and
/// the rows are read and the view redrawn once per display frame (`TerminalGridView.flushViewportScroll()`), however
/// many events the frame brought.
struct TerminalViewportScrollState: Sendable, Equatable {
    /// Where the viewport was, and the line numbers its rows were read with, before the first scroll not yet drawn.
    struct Pending: Sendable, Equatable {
        var offset: Int
        var lines: TerminalLineNumbers
    }

    var pending: Pending?
    /// Engine snapshots taken to read the viewport's rows (read by tests).
    var reads = 0
}
