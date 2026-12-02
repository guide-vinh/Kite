import AppKit
import CoreKit
import os
import SwiftUI

/// The Chat list (CHATVIEW, ADR 2026-12-02 chat list NSTableView): a view-based `NSTableView` whose rows are SwiftUI
/// views in `NSHostingView`s, with heights measured once per row revision and width (`ChatRowHeights`). It applies the
/// view model's journal in place: appended rows are inserted (and followed when the list was at its bottom), changed
/// rows are measured again with the first visible row kept where it was when the change is above it, anything else
/// reloads. It reports whether its bottom is in view (follow mode, the "New messages" pill).
@MainActor
final class ChatListController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let scroll = NSScrollView()
    let table = ChatTableView()
    private(set) var chat: ChatViewModel
    private(set) var environment: ChatRowEnvironment
    private var heights = ChatRowHeights()
    private let sizer = NSHostingController(rootView: AnyView(EmptyView()))
    /// Appended rows scrolled past before they were measured (`+Deferred`).
    var deferred = ChatDeferredRows()
    var measuringTask: Task<Void, Never>?
    /// The rows the table holds: appended items go in a few per turn (`+Deferred`), so this trails `chat.items`.
    var shownCount = 0
    var insertingTask: Task<Void, Never>?
    private var seenSequence = 0
    private var seenScrollRequest = 0

    init(chat: ChatViewModel, environment: ChatRowEnvironment) {
        self.chat = chat
        self.environment = environment
        super.init()
        configure()
        seenSequence = chat.listSequence
        seenScrollRequest = chat.scrollToBottomRequest
        shownCount = chat.items.count
        table.reloadData()
    }

    /// The view model or the environment changed: applies what changed since the last update.
    func update(chat newChat: ChatViewModel, environment newEnvironment: ChatRowEnvironment) {
        if newChat !== chat || newEnvironment != environment {
            chat = newChat
            environment = newEnvironment
            seenSequence = chat.listSequence
            labelList()
            reload()
        } else {
            apply(chat.journal.changes(since: seenSequence))
            seenSequence = chat.journal.sequence
        }
        if chat.scrollToBottomRequest != seenScrollRequest {
            seenScrollRequest = chat.scrollToBottomRequest
            scrollToBottom()
        }
    }

    // MARK: Data source and delegate

    func numberOfRows(in _: NSTableView) -> Int {
        shownCount
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard chat.items.indices.contains(row) else {
            return 1
        }
        let item = chat.items[row]
        let width = tableView.bounds.width
        guard width > 0 else {
            return 1 // Not laid out yet: measured when the list gets its width (`clipFrameChanged`).
        }
        let key = ChatRowHeights.Key(id: item.id, revision: chat.revision(of: item.id), width: width)
        if let height = heights[key] {
            return height
        }
        if deferred.contains(item.id) {
            return deferred.estimate
        }
        return measure(item, width: width)
    }

    /// Measures `item` at `width` (SwiftUI sizing, the costly part of an append) and keeps the height.
    @discardableResult
    func measure(_ item: ChatItem, width: CGFloat) -> CGFloat {
        let key = ChatRowHeights.Key(id: item.id, revision: chat.revision(of: item.id), width: width)
        if let height = heights[key] {
            return height
        }
        sizer.rootView = rowView(item)
        let size = sizer.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
        let height = max(1, size.height.rounded(.up))
        heights[key] = height
        deferred.noteMeasured(height)
        return height
    }

    func tableView(_ tableView: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: ChatListCell.identifier, owner: nil) as? ChatListCell
            ?? ChatListCell(frame: .zero)
        if chat.items.indices.contains(row) {
            cell.host.rootView = rowView(chat.items[row])
        }
        return cell
    }

    func tableView(_: NSTableView, shouldSelectRow _: Int) -> Bool {
        false
    }

    // MARK: Applying changes

    private func apply(_ changes: [ChatListJournal.Change]) {
        guard !changes.isEmpty else {
            return
        }
        guard !changes.contains(.reload) else {
            reload()
            return
        }
        let wasAtBottom = isAtBottom
        let shownRows = table.numberOfRows
        for case let .update(id) in changes {
            if let row = chat.indexByID[id], row < shownRows {
                remeasure(row)
            }
        }
        insertNewRows(followingBottom: wasAtBottom)
        reportPosition()
    }

    /// Everything changed (a reset, removed rows, a new environment): reloads and shows the newest rows.
    private func reload() {
        heights.removeAll()
        deferred.removeAll()
        measuringTask?.cancel()
        insertingTask?.cancel()
        insertingTask = nil
        shownCount = chat.items.count
        table.reloadData()
        scrollToBottom()
    }

    /// Measures `row` again; when it ends above the first visible point, the view scrolls by the change so what the
    /// user reads does not move.
    private func remeasure(_ row: Int) {
        let clip = scroll.contentView
        let visibleTop = clip.bounds.minY
        let before = table.rect(ofRow: row)
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        table.noteHeightOfRows(withIndexesChanged: IndexSet(integer: row))
        NSAnimationContext.endGrouping()
        table.reloadData(forRowIndexes: IndexSet(integer: row), columnIndexes: IndexSet(integer: 0))
        guard before.maxY <= visibleTop + 1 else {
            return
        }
        let delta = table.rect(ofRow: row).height - before.height
        if delta != 0 {
            clip.scroll(to: NSPoint(x: clip.bounds.minX, y: visibleTop + delta))
            scroll.reflectScrolledClipView(clip)
        }
    }

    /// The list's VoiceOver label in the view's language.
    private func labelList() {
        let locale = environment.locale
        table.setAccessibilityLabel(ChatText.listLabel(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
    }

    private func rowView(_ item: ChatItem) -> AnyView {
        AnyView(environment.apply(to: ChatRowView(item: item, chat: chat, codeFont: environment.codeFont)))
    }

    private func configure() {
        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("ChatListColumn"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.style = .plain
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.intercellSpacing = .zero
        table.selectionHighlightStyle = .none
        table.backgroundColor = .clear
        table.gridStyleMask = []
        table.dataSource = self
        table.delegate = self
        labelList()
        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.contentView.postsBoundsChangedNotifications = true
        scroll.contentView.postsFrameChangedNotifications = true
        observeScrolling()
    }
}
