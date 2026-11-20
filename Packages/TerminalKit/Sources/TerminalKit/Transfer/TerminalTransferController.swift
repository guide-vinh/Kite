import AppKit

/// Drops and ⌘V of files and images on one terminal view, shared by both engines' views (step 50 W2, A8). The view
/// forwards its drag-destination calls and its image pastes here; this decides what to type and shows the drop
/// highlight and the image hint (neither ever taking a click or focus). The hint sits on top of the view; the highlight
/// sits in the content padding around it, in the view's superview, so it never covers a cell (step 50 X4b). Nothing
/// it handles is logged.
@MainActor
final class TerminalTransferController {
    /// ⌃V: Claude Code and Codex read an image from the pasteboard on it.
    static let agentImagePasteKey: [UInt8] = [0x16]

    /// Whether the session takes drops now: its shell runs (an exited or failed tab takes none). The session sets it.
    var isAccepting: @MainActor () -> Bool = { true }
    /// Whether Claude Code or Codex runs in the tab's foreground; the session sets it (its foreground inspection).
    var agentInForeground: @MainActor () async -> Bool = { false }
    /// Where ⌘V reads; the general pasteboard, as the engines' own paste. A test seam.
    var pasteboard: NSPasteboard = .general
    /// How long the hint stays. A test seam.
    var hintDuration = TerminalKitTiming.pasteHintDuration
    /// The image paste under way (it waits for the foreground inspection) and the hint's dismissal; tests wait on them.
    private(set) var imagePasteTask: Task<Void, Never>?
    private(set) var hintDismissal: Task<Void, Never>?
    /// Called after the hint showed or hid (the Kite view moves its "new output below" pill above it; KX-05).
    var onHintVisibilityChange: (() -> Void)?

    let highlightView = TerminalDropHighlightView(frame: .zero)
    let hintView = TerminalPasteHintView(frame: .zero)
    private weak var host: NSView?
    /// The operation the drag hovering over the view gets (`[]`: not one the terminal takes).
    private var hoverOperation: NSDragOperation = []

    /// Adds the (hidden) hint on top of `host`; the highlight goes beside it in `layout()`.
    func install(in host: NSView) {
        self.host = host
        host.addSubview(hintView)
        layout()
    }

    /// Places the highlight around the host in its superview (`TerminalDropHighlightView.place(around:)`; taken out
    /// while the host has none) and the hint; the host calls it when its size or superview changes.
    func layout() {
        guard let host else {
            return
        }
        highlightView.place(around: host)
        hintView.place(in: host.bounds, flipped: host.isFlipped)
    }

    var isHighlighted: Bool {
        !highlightView.isHidden
    }

    var isHintShown: Bool {
        !hintView.isHidden
    }

    // MARK: Drops

    func draggingEntered(_ info: any NSDraggingInfo) -> NSDragOperation {
        hoverOperation = droppedText(info) == nil ? [] : .copy
        setHighlighted(!hoverOperation.isEmpty)
        return hoverOperation
    }

    func draggingUpdated(_: any NSDraggingInfo) -> NSDragOperation {
        hoverOperation
    }

    func draggingEnded() {
        hoverOperation = []
        setHighlighted(false)
    }

    /// The text the drop types (escaped paths with a trailing space, or the dropped text), or `nil` when the terminal
    /// does not take it; the highlight goes in either case.
    func performDrop(_ info: any NSDraggingInfo) -> String? {
        draggingEnded()
        return droppedText(info)
    }

    /// The text of a drop the terminal takes now: file URLs or text, while the session runs. Text dragged from inside
    /// Kite counts only from a text view (the editor): a project rail tile carries its path as private plain text.
    private func droppedText(_ info: any NSDraggingInfo) -> String? {
        guard isAccepting(), let content = TerminalTransferContent.dropped(from: info.draggingPasteboard) else {
            return nil
        }
        if !content.isFileURLs, let source = info.draggingSource, !(source is NSText) {
            return nil
        }
        return content.typedText
    }

    func setHighlighted(_ highlighted: Bool) {
        guard highlightView.isHidden == highlighted else {
            return
        }
        if highlighted {
            layout()
        }
        highlightView.isHidden = !highlighted
        highlightView.needsDisplay = highlighted
    }

    // MARK: Image paste

    /// ⌘V with only an image: with `pastesIntoAgents` on and the session running, asks whether Claude Code or Codex
    /// runs in the foreground; if so `sendKey` gets ⌃V, else the hint shows. Off: nothing, as before.
    func pasteImage(pastesIntoAgents: Bool, sendKey: @escaping @MainActor ([UInt8]) -> Void) {
        guard pastesIntoAgents, isAccepting() else {
            return
        }
        imagePasteTask?.cancel()
        let isAgent = agentInForeground
        imagePasteTask = Task { [weak self] in
            let agentRuns = await isAgent()
            guard !Task.isCancelled, let self else {
                return
            }
            if agentRuns {
                sendKey(Self.agentImagePasteKey)
            } else {
                showHint(TerminalTransferStrings.imageHint)
            }
        }
    }

    /// Shows `text` on the hint card, announces it to VoiceOver and hides it after `hintDuration`; a new hint
    /// replaces one still shown and starts its time again.
    func showHint(_ text: String) {
        hintView.label.stringValue = text
        hintView.isHidden = false
        hintView.needsDisplay = true
        layout()
        onHintVisibilityChange?()
        if let host {
            NSAccessibility.post(element: host, notification: .announcementRequested, userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
        }
        hintDismissal?.cancel()
        let duration = hintDuration
        hintDismissal = Task { [weak self] in
            try? await Task.sleep(for: duration) // A cancelled sleep is a newer hint; it is checked just below.
            guard !Task.isCancelled else {
                return
            }
            self?.hintView.isHidden = true
            self?.onHintVisibilityChange?()
        }
    }
}
