import AppKit

/// Following the bottom (CHATVIEW, design §5): the list is "at the bottom" when its end is within
/// `Layout.chatFollowSlack` of the view's end; it says so to the view model on every scroll, and a width change
/// measures the rows again (keeping the bottom in view when it was).
extension ChatListController {
    var isAtBottom: Bool {
        let visible = scroll.contentView.bounds
        return visible.maxY >= table.bounds.height - Layout.chatFollowSlack
    }

    func scrollToBottom() {
        table.layoutSubtreeIfNeeded()
        let clip = scroll.contentView
        let bottom = max(0, table.bounds.height - clip.bounds.height)
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: bottom))
        scroll.reflectScrolledClipView(clip)
        reportPosition()
    }

    func reportPosition() {
        chat.noteAtBottom(isAtBottom)
    }

    func observeScrolling() {
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(clipBoundsChanged), name: NSView.boundsDidChangeNotification,
            object: scroll.contentView
        )
        center.addObserver(
            self, selector: #selector(clipFrameChanged), name: NSView.frameDidChangeNotification,
            object: scroll.contentView
        )
    }

    @objc private func clipBoundsChanged(_: Notification) {
        reportPosition()
    }

    /// The list's width changed: every row's height may have (wrapping); only rows that are drawn are measured now.
    @objc private func clipFrameChanged(_: Notification) {
        guard table.numberOfRows > 0 else {
            return
        }
        let wasAtBottom = chat.isAtBottom
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        table.noteHeightOfRows(withIndexesChanged: IndexSet(0 ..< table.numberOfRows))
        NSAnimationContext.endGrouping()
        if wasAtBottom {
            scrollToBottom()
        }
    }
}
