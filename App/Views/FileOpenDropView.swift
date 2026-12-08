import AppKit

/// A place where dropped files open (FR-PRJ-13): the editor area, a tab strip, Welcome. It takes drags of files from
/// any
/// app and from the Files tree, offers a copy (nothing is copied or moved: the files open) and hands them over once the
/// drag is over (`WorkAfterDrag`). Clicks never reach it. In front of the editor it takes the files before the text
/// view,
/// which would insert them as text; text and tab drags carry no file and pass it by.
final class FileOpenDropView: NSView {
    var onHover: @MainActor (Bool) -> Void = { _ in }
    /// `nil`: no drop is taken.
    var onDrop: (@MainActor ([URL]) -> Void)?
    private var isHovered = false
    private let afterDrag = WorkAfterDrag()

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    // MARK: NSDraggingDestination

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        draggingUpdated(sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        let isTaken = accepts(sender)
        setHovered(isTaken)
        return isTaken ? .copy : []
    }

    override func draggingExited(_: (any NSDraggingInfo)?) {
        setHovered(false)
    }

    override func draggingEnded(_: any NSDraggingInfo) {
        setHovered(false)
        afterDrag.dragEnded()
    }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        setHovered(false)
        let files = sender.draggingPasteboard.droppedFileURLs()
        guard let onDrop, accepts(sender), !files.isEmpty else { return false }
        afterDrag.hold { onDrop(files) }
        return true
    }

    override func concludeDragOperation(_: (any NSDraggingInfo)?) {
        afterDrag.dropConcluded()
    }

    // MARK: Private

    private func accepts(_ info: any NSDraggingInfo) -> Bool {
        onDrop != nil && info.draggingSourceOperationMask.contains(.copy)
            && info.draggingPasteboard.availableType(from: [.fileURL]) != nil
    }

    private func setHovered(_ hovered: Bool) {
        guard hovered != isHovered else { return }
        isHovered = hovered
        onHover(hovered)
    }
}
