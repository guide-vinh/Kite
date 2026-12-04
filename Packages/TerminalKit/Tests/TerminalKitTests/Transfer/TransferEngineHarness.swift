import AppKit
import CoreKit
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// The Kite engine's REAL terminal view in a window (no process, `GridInputHarness`), with a private pasteboard for
/// ⌘V, its transfer controller and the bytes it would write to the pty. Drops arrive through the view's
/// drag-destination methods with a `FakeDraggingInfo`; ⌘V through the view's `paste(_:)` action.
@MainActor
final class TransferEngineHarness {
    static let bracketStart: [UInt8] = Array("\u{1B}[200~".utf8)
    static let bracketEnd: [UInt8] = Array("\u{1B}[201~".utf8)

    let pasteboard = TransferPasteboard.make()
    let view: NSView
    let window: NSWindow
    let transfer: TerminalTransferController
    private let grid: GridInputHarness

    init(pastesImagesIntoAgents: Bool = true) throws {
        let behavior = TerminalInputBehavior(pastesImagesIntoAgents: pastesImagesIntoAgents)
        let harness = try GridInputHarness(pasteboard: pasteboard)
        harness.view.inputBehavior = { behavior }
        grid = harness
        view = harness.view
        window = harness.window
        transfer = harness.view.transfer
        transfer.agentInForeground = { false }
    }

    deinit {
        MainActor.assumeIsolated {
            pasteboard.releaseGlobally()
        }
    }

    var bytes: [UInt8] {
        grid.bytes
    }

    func feed(_ text: String) {
        grid.feed(text)
    }

    func enableBracketedPaste() {
        feed("\u{1B}[?2004h")
    }

    /// The paste menu item / ⌘V action.
    func paste() {
        grid.view.paste(nil)
    }

    /// Hover, then drop: the hover's operation, whether the highlight showed while hovering, the drop's result.
    func drop(_ info: FakeDraggingInfo) -> (hover: NSDragOperation, highlighted: Bool, accepted: Bool) {
        let hover = view.draggingEntered(info)
        let highlighted = transfer.isHighlighted
        _ = view.draggingUpdated(info)
        let accepted = view.performDragOperation(info)
        return (hover, highlighted, accepted)
    }
}
