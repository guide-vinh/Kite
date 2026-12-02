import AppKit
import CoreKit

/// The append budget (CHATVIEW, design §7: < 16 ms of main thread per append; Lead note b). Measuring a row and drawing
/// its SwiftUI cell are the costly parts of an append, so appended rows go into the table at most
/// `Limits.chatRowsPerInsert` per turn of the main run loop (a long append appears over a few frames, following the
/// bottom), and a turn measures at once only the rows it shows: following the bottom,
/// the newest rows back up to a viewport's height; otherwise none (they are all below the view). The others are drawn
/// at an estimate (`ChatDeferredRows`) and measured on later turns of the main run loop, at most
/// `Timing.chatDeferredMeasureSlice` per turn; the bottom stays in view when it was, and a row that ends above the view
/// moves nothing the user reads.
extension ChatListController {
    /// Inserts the next appended rows (at most `Limits.chatRowsPerInsert`), keeping the bottom in view when it was;
    /// the rest follow on the next turns.
    func insertNewRows(followingBottom: Bool) {
        let start = ContinuousClock.now
        let shown = shownCount
        let end = min(chat.items.count, shown + Limits.chatRowsPerInsert)
        guard end > shown else {
            return
        }
        deferMeasuring(shown ..< end, followingBottom: followingBottom)
        shownCount = end
        table.insertRows(at: IndexSet(shown ..< end), withAnimation: [])
        if followingBottom {
            scrollToBottom()
        }
        // The new rows' views now rather than at the next display, so the time logged is the whole turn's.
        scroll.layoutSubtreeIfNeeded()
        let elapsed = (ContinuousClock.now - start).inMilliseconds
        chat.services.logger.debug(
            "Chat list: inserted \(end - shown, privacy: .public) rows in \(elapsed, format: .fixed(precision: 2), privacy: .public) ms"
        )
        if end < chat.items.count {
            insertRestSoon()
        }
        measureDeferredSoon()
    }

    private func insertRestSoon() {
        guard insertingTask == nil else {
            return
        }
        insertingTask = Task { [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled else {
                return
            }
            insertingTask = nil
            insertNewRows(followingBottom: isAtBottom)
            reportPosition()
        }
    }

    func deferMeasuring(_ rows: Range<Int>, followingBottom: Bool) {
        let width = table.bounds.width
        guard width > 0 else {
            return // Not laid out yet: every row is measured when the list gets its width.
        }
        var room = followingBottom ? scroll.contentView.bounds.height : 0
        for row in rows.reversed() where chat.items.indices.contains(row) {
            let item = chat.items[row]
            if room > 0 {
                room -= measure(item, width: width)
            } else {
                deferred.insert(item.id)
            }
        }
    }

    func measureDeferredSoon() {
        guard !deferred.isEmpty, measuringTask == nil else {
            return
        }
        measuringTask = Task { [weak self] in
            while !Task.isCancelled {
                await Task.yield()
                guard let self, measureDeferredSlice() else {
                    break
                }
            }
            self?.measuringTask = nil
        }
    }

    /// Measures deferred rows for one slice; `true` while some are left.
    private func measureDeferredSlice() -> Bool {
        let width = table.bounds.width
        guard width > 0 else {
            return false
        }
        let following = isAtBottom
        let visibleTop = scroll.contentView.bounds.minY
        let start = ContinuousClock.now
        var changed = IndexSet()
        var shift: CGFloat = 0
        while ContinuousClock.now - start < Timing.chatDeferredMeasureSlice, let id = deferred.popFirst() {
            guard let row = chat.indexByID[id], row < table.numberOfRows else {
                continue
            }
            let before = table.rect(ofRow: row)
            let height = measure(chat.items[row], width: width)
            changed.insert(row)
            if before.maxY <= visibleTop + 1 {
                shift += height - before.height
            }
        }
        apply(heightsChangedIn: changed, following: following, shift: shift)
        return !deferred.isEmpty
    }

    private func apply(heightsChangedIn rows: IndexSet, following: Bool, shift: CGFloat) {
        guard !rows.isEmpty else {
            return
        }
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        table.noteHeightOfRows(withIndexesChanged: rows)
        NSAnimationContext.endGrouping()
        if following {
            scrollToBottom()
        } else if shift != 0 {
            let clip = scroll.contentView
            clip.scroll(to: NSPoint(x: clip.bounds.minX, y: clip.bounds.minY + shift))
            scroll.reflectScrolledClipView(clip)
        }
    }
}
