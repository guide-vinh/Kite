import AppKit
import CoreKit
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// One engine's REAL terminal view in a window (no process), with a private pasteboard for ⌘V, its transfer controller
/// and the bytes it would write to the pty: SwiftTerm through `TerminalInputHarness` (the session's `insert(text:)`
/// path), the Kite engine through `GridInputHarness`. Drops arrive through the view's drag-destination methods with a
/// `FakeDraggingInfo`; ⌘V through the view's `paste(_:)` action.
@MainActor
final class TransferEngineHarness {
    enum Engine: CaseIterable, CustomStringConvertible, Sendable {
        case swiftTerm
        case kite

        var description: String {
            switch self {
            case .swiftTerm: "SwiftTerm"
            case .kite: "Kite"
            }
        }
    }

    static let bracketStart: [UInt8] = Array("\u{1B}[200~".utf8)
    static let bracketEnd: [UInt8] = Array("\u{1B}[201~".utf8)

    let pasteboard = TransferPasteboard.make()
    let view: NSView
    let window: NSWindow
    let transfer: TerminalTransferController
    private let readBytes: () -> [UInt8]
    private let feedText: (String) -> Void
    private let swiftTerm: TerminalInputHarness?
    private let grid: GridInputHarness?

    init(_ engine: Engine, pastesImagesIntoAgents: Bool = true) throws {
        let behavior = TerminalInputBehavior(pastesImagesIntoAgents: pastesImagesIntoAgents)
        switch engine {
        case .swiftTerm:
            let harness = try TerminalInputHarness(mode: .legacy)
            let view = harness.session.terminalView
            view.inputBehavior = { behavior }
            view.transfer.pasteboard = pasteboard
            view.transfer.isAccepting = { true } // The harness starts no shell; `isShellRunning` is tested apart.
            swiftTerm = harness
            grid = nil
            self.view = view
            window = harness.window
            transfer = view.transfer
            readBytes = { harness.bytes }
            feedText = { harness.feed($0) }
        case .kite:
            let harness = try GridInputHarness(pasteboard: pasteboard)
            harness.view.inputBehavior = { behavior }
            swiftTerm = nil
            grid = harness
            view = harness.view
            window = harness.window
            transfer = harness.view.transfer
            readBytes = { harness.bytes }
            feedText = { harness.feed($0) }
        }
        transfer.agentInForeground = { false }
    }

    deinit {
        MainActor.assumeIsolated {
            pasteboard.releaseGlobally()
        }
    }

    var bytes: [UInt8] {
        readBytes()
    }

    func feed(_ text: String) {
        feedText(text)
    }

    func enableBracketedPaste() {
        feed("\u{1B}[?2004h")
    }

    /// The paste menu item / ⌘V action.
    func paste() {
        switch view {
        case let swiftTermView as KiteTerminalView: swiftTermView.paste(swiftTermView)
        case let gridView as TerminalGridView: gridView.paste(nil)
        default: Issue.record("unknown terminal view")
        }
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
