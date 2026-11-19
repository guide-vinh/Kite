import TerminalCore
@testable import TerminalKit

/// The selection a KE-D selection-copy run keeps on the Kite view (brief KE-D item 4), set as the view's `selection`
/// (what a drag leaves) and set again whenever output cleared it, so the view has a selection for (almost) the whole
/// stream:
/// - `none`: no selection;
/// - `live`: the live region's status row (`ParityLiveRegion.statusText`, found on screen from the bottom). Ink
///   rewrites the region every frame; new transcript rows move it down, so the selected line then holds other text and
///   the view clears it after `selectionOutputCheckDelay` (then it is selected again);
/// - `transcript`: three whole lines from screen row `transcriptTopRow`, which scroll into the scrollback as rows are
///   added (selected again when their first line left the buffer).
@MainActor
struct ParitySelectionHold {
    enum Kind: String, CaseIterable {
        case none
        case live
        case transcript
    }

    static let transcriptTopRow = 2
    static let transcriptLines = 3
    static let statusMark = "for shortcuts"

    let kind: Kind
    /// Times a selection was set (the first one included).
    private(set) var selections = 0
    /// Frames rendered with a selection on the view.
    private(set) var framesWithSelection = 0

    init(_ kind: Kind) {
        self.kind = kind
    }

    /// Selects again when the view has no selection (outside the timed part of a frame).
    mutating func ensure(on view: TerminalGridView, engine: TerminalEngine) {
        guard kind != .none, view.selection == nil else {
            return
        }
        let reader = engine.reader()
        guard let selection = select(in: reader) else {
            return
        }
        view.selection = selection
        selections += 1
    }

    /// Counts a frame rendered while the view had a selection.
    mutating func noteFrame(on view: TerminalGridView) {
        if view.selection != nil {
            framesWithSelection += 1
        }
    }

    private func select(in reader: TerminalBufferReader) -> TerminalSelection? {
        let screen = reader.screenFirstLine ..< reader.screenFirstLine + ParityStream.rows
        switch kind {
        case .none:
            return nil
        case .live:
            guard let line = screen.reversed().first(where: { Self.text(reader, $0).contains(Self.statusMark) }) else {
                return nil
            }
            return TerminalSelection.begin(
                at: TerminalTextPosition(line: line, column: 0), granularity: .line, in: reader
            )
        case .transcript:
            let top = reader.screenFirstLine + Self.transcriptTopRow
            var selection = TerminalSelection.begin(
                at: TerminalTextPosition(line: top, column: 0), granularity: .line, in: reader
            )
            selection.extend(to: TerminalTextPosition(line: top + Self.transcriptLines - 1, column: 0), in: reader)
            return selection
        }
    }

    private static func text(_ reader: TerminalBufferReader, _ number: Int) -> String {
        guard let line = reader.line(number) else {
            return ""
        }
        return (0 ..< line.columns).map { String(String.UnicodeScalarView(line.characters(at: $0))) }.joined()
    }
}
