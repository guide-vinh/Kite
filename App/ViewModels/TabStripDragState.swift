import CoreGraphics
import Foundation
import Observation

/// A tab drag in one project window (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips): which tab is being
/// dragged and the strip slot it would drop into (the insertion line). A terminal drags within the panel's strip and
/// the editor strip and between them; a file or diff tab only within the editor strip. `.onDrag` has no end callback,
/// so `dragged` may outlive a drag that ended elsewhere: a drop acts only when its payload names the dragged tab
/// (`payload(of:)`), and the next drag replaces it.
@MainActor
@Observable
final class TabStripDragState {
    /// A strip a tab can drop into.
    enum Strip: Sendable, Hashable {
        /// The terminal panel's strip (its pills).
        case panel
        /// The editor area's strip (file, diff and terminal chips).
        case editor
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

    /// The tab being dragged, from `begin(_:)` until a drop (or the next drag).
    @ObservationIgnored private(set) var dragged: Item?
    /// Whether the dragged tab may drop into the panel (a terminal), set with it.
    @ObservationIgnored private(set) var draggedIsTerminal = false
    /// The insertion line's place while a dragged tab hovers a strip that takes it; `nil` otherwise.
    var target: Target?
    /// Each strip's chips' frames in that strip's coordinate space (`TabStripChipDrag` reports them), for the drop.
    @ObservationIgnored private var chipFrames: [Strip: [UUID: CGRect]] = [:]

    /// Notes chip `id`'s frame in `strip` (`nil`: the chip left the strip).
    func setChipFrame(_ frame: CGRect?, of id: UUID, in strip: Strip) {
        chipFrames[strip, default: [:]][id] = frame
    }

    /// The frames of the chips `order` names, in that order (a chip not laid out yet is left out).
    func chipFrames(_ order: [UUID], in strip: Strip) -> [CGRect] {
        let frames = chipFrames[strip] ?? [:]
        return order.compactMap { frames[$0] }
    }

    /// A drag of `item` started; `isTerminal`: it shows a terminal (only those may drop into the panel).
    func begin(_ item: Item, isTerminal: Bool) {
        dragged = item
        draggedIsTerminal = isTerminal
        target = nil
    }

    /// Whether the dragged tab may drop into `strip`.
    func accepts(_ strip: Strip) -> Bool {
        guard dragged != nil else {
            return false
        }
        return strip == .editor || draggedIsTerminal
    }

    /// The dragged tab when `payload` names it (the drop's own item), ending the drag; `nil` for a foreign drop.
    func takeDragged(payload: String?) -> Item? {
        defer {
            dragged = nil
            target = nil
        }
        guard let dragged, payload == Self.payload(of: dragged) else {
            return nil
        }
        return dragged
    }

    /// The text a drag of `item` carries (`TabStripDragItem`).
    nonisolated static func payload(of item: Item) -> String {
        switch item {
        case let .panelTerminal(id): "panel-terminal:\(id.uuidString)"
        case let .editorTab(id): "editor-tab:\(id.uuidString)"
        }
    }
}
