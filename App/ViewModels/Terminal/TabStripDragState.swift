import CoreGraphics
import Foundation
import Observation

/// A tab drag in one project window (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips): which tab is being
/// dragged, the strip slot it would drop into (the insertion line) and the chips' frames. A terminal drags within the
/// panel's strip and the editor strip and between them; a file or diff tab only within the editor strip.
///
/// The chip's drag session ends the drag (`end(ofPress:)`), after the drop if there is one. As a fallback the state
/// watches the mouse button from `begin` (`isPointerDown`, every `pollInterval`) and ends the drag `dropGrace` after it
/// is up, so a drag that ended outside (or was cancelled with Esc) leaves no state behind and other data dragged over a
/// strip later shows no line. Never at once: the button is up a moment before the drop arrives, and a drop that found
/// no dragged tab was lost (about one drop in 40 in the live check DT.pointer).
@MainActor
@Observable
final class TabStripDragState {
    /// A strip a tab can drop into.
    enum Strip: Sendable, Hashable {
        /// The terminal panel's strip (its pills).
        case panel
        /// The editor area's strip (file, diff and terminal chips); the primary (leading) pane's while split.
        case editor
        /// The secondary (trailing) pane's strip while the editor area is split (SPLIT).
        case secondaryEditor

        /// The strip of editor pane `pane`.
        static func editor(_ pane: EditorPane) -> Self {
            pane == .primary ? .editor : .secondaryEditor
        }

        /// The editor pane this strip belongs to; `nil` for the terminal panel's.
        var editorPane: EditorPane? {
            switch self {
            case .panel: nil
            case .editor: .primary
            case .secondaryEditor: .secondary
            }
        }
    }

    /// A dragged tab.
    enum Item: Sendable, Equatable {
        /// A panel pill: terminal `id`.
        case panelTerminal(UUID)
        /// An editor strip chip: `EditorTab.id` (a file, diff or terminal tab).
        case editorTab(UUID)
    }

    /// Where the insertion line is: a strip and a slot (0…its tab count).
    struct Target: Sendable, Equatable {
        let strip: Strip
        let slot: Int
    }

    /// The tab being dragged, from `begin(_:isTerminal:)` until its drag session ends.
    @ObservationIgnored private(set) var dragged: Item?
    /// Whether the dragged tab may drop into the panel (a terminal), set with it.
    @ObservationIgnored private(set) var draggedIsTerminal = false
    /// The insertion line's place while a dragged tab hovers a strip that takes it; `nil` otherwise.
    var target: Target?
    /// Whether a tab drag is in flight (observed: the editor area's edge drop zones exist only then, SPLIT).
    private(set) var isDragging = false
    /// The editor area's edge the dragged tab hovers (its drop splits there, SPLIT); `nil` otherwise.
    var edgeTarget: EditorPane?
    /// Each strip's chips' frames in that strip's coordinate space (`TabStripChipDrag` reports them), for the drop.
    @ObservationIgnored private var chipFrames: [Strip: [UUID: CGRect]] = [:]
    @ObservationIgnored private let isPointerDown: @MainActor () -> Bool
    @ObservationIgnored private let pollInterval: Duration
    @ObservationIgnored private let dropGrace: Duration
    @ObservationIgnored private var endWatch: Task<Void, Never>?
    /// The press (mouse-down timestamp) that began the drag; `nil` when none was given.
    @ObservationIgnored private var press: TimeInterval?

    /// `isPointerDown`: whether the mouse button that started the drag is still down (the app passes
    /// `NSEvent.pressedMouseButtons`; tests a fake).
    init(
        isPointerDown: @escaping @MainActor () -> Bool,
        pollInterval: Duration = Timing.tabDragEndPoll,
        dropGrace: Duration = Timing.tabDragDropGrace
    ) {
        self.isPointerDown = isPointerDown
        self.pollInterval = pollInterval
        self.dropGrace = dropGrace
    }

    /// A drag of `item` started by the press `press` (the mouse-down's timestamp; `nil`: none known); `isTerminal`: it
    /// shows a terminal (only those may drop into the panel). Returns whether the drag began.
    @discardableResult
    func begin(_ item: Item, isTerminal: Bool, press: TimeInterval? = nil) -> Bool {
        // One press, one drag: another chip under the same press (its monitor saw it too) must not replace the tab of
        // the drag session that already started (DROPFOCUS).
        guard press == nil || press != self.press || !isDragging else {
            return false
        }
        self.press = press
        dragged = item
        draggedIsTerminal = isTerminal
        target = nil
        edgeTarget = nil
        isDragging = true
        endWatch?.cancel()
        endWatch = Task { [weak self, pollInterval, dropGrace] in
            while let self, isPointerDown() {
                // `try?`: the sleep throws only when cancelled (a newer drag), checked next.
                try? await Task.sleep(for: pollInterval)
                guard !Task.isCancelled else { return }
            }
            try? await Task.sleep(for: dropGrace) // The same: cancelled by the drop's end or a newer drag.
            guard !Task.isCancelled else { return }
            self?.end()
        }
        return true
    }

    /// The drag session started by `press` ended (its drop, if any, was made): ends the drag, unless it is a newer one.
    func end(ofPress press: TimeInterval) {
        guard press == self.press else { return }
        end()
    }

    /// Ends the drag: no dragged tab, no line.
    func end() {
        endWatch?.cancel()
        endWatch = nil
        dragged = nil
        target = nil
        edgeTarget = nil
        isDragging = false
    }

    /// Whether the dragged tab may drop into `strip`.
    func accepts(_ strip: Strip) -> Bool {
        guard dragged != nil else {
            return false
        }
        return strip != .panel || draggedIsTerminal
    }

    /// Notes chip `id`'s frame in `strip`.
    func setChipFrame(_ frame: CGRect, of id: UUID, in strip: Strip) {
        chipFrames[strip, default: [:]][id] = frame
    }

    /// The frames of the chips `order` names, in that order (a chip not laid out yet is left out).
    func chipFrames(_ order: [UUID], in strip: Strip) -> [CGRect] {
        let frames = chipFrames[strip] ?? [:]
        return order.compactMap { frames[$0] }
    }

    /// The text a drag of `item` carries (`TabStripDragItem`).
    nonisolated static func payload(of item: Item) -> String {
        switch item {
        case let .panelTerminal(id): "panel-terminal:\(id.uuidString)"
        case let .editorTab(id): "editor-tab:\(id.uuidString)"
        }
    }

    /// `item` when the dropped `payload` names it (the drop is that drag's own item); `nil` for a foreign drop.
    nonisolated static func dropped(_ item: Item?, payload: String?) -> Item? {
        guard let item, payload == Self.payload(of: item) else {
            return nil
        }
        return item
    }
}
