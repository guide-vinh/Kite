import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// `ChatListController` in a real window over a fake reader: a reset shows the newest rows, appends follow the
/// bottom or raise the pill, and a row growing above the viewport does not move what the user reads.
@MainActor
struct ChatListControllerTests {
    private typealias F = ChatViewModelFixture

    private static func tool(_ index: Int) -> ChatItem {
        ChatItem(id: "tool:\(index)", kind: .toolCall(ChatToolCall(
            id: "\(index)", name: "Bash", summary: "make test \(index)", status: .ok,
            resultPreview: (1 ... 8).map { "line \($0) of the output of command \(index)" }.joined(separator: "\n")
        )))
    }

    private static func host(_ chat: ChatViewModel) -> (ChatListController, NSWindow) {
        let environment = ChatRowEnvironment(
            palette: Palette(theme: .kiteSky), scale: UITextSize.medium.scale, locale: Locale(identifier: "en"),
            codeFont: Font(NSFont.monospacedSystemFont(ofSize: 12, weight: .regular))
        )
        let controller = ChatListController(chat: chat, environment: environment)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 400), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.scroll
        window.layoutIfNeeded()
        return (controller, window)
    }

    private static func sync(_ controller: ChatListController, _ chat: ChatViewModel) {
        controller.update(chat: chat, environment: controller.environment)
        controller.scroll.window?.layoutIfNeeded()
    }

    /// The last row's frame is inside the visible part of the list.
    private static func lastRowIsVisible(_ controller: ChatListController) -> Bool {
        let rows = controller.table.numberOfRows
        guard rows > 0 else {
            return false
        }
        let last = controller.table.rect(ofRow: rows - 1)
        let visible = controller.scroll.contentView.bounds
        return last.maxY <= visible.maxY + 1 && last.maxY > visible.minY
    }

    @Test func appendsFollowTheBottomOrRaiseThePill() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: (0 ..< 200).map(Self.tool), reset: true))
        let (controller, window) = Self.host(chat)
        defer { window.close() }
        Self.sync(controller, chat)
        #expect(Self.lastRowIsVisible(controller), "a reset shows the newest rows")
        for round in 0 ..< 5 {
            _ = await fixture.send(ChatTranscriptDelta(inserted: (0 ..< 3).map { Self.tool(1000 + round * 3 + $0) }))
            Self.sync(controller, chat)
            #expect(Self.lastRowIsVisible(controller), "round \(round): following")
        }
        #expect(!chat.hasNewMessages)
        controller.scroll.contentView.scroll(to: NSPoint(x: 0, y: 200))
        controller.scroll.reflectScrolledClipView(controller.scroll.contentView)
        #expect(!chat.isAtBottom, "the scroll was reported")
        _ = await fixture.send(ChatTranscriptDelta(inserted: [Self.tool(2000)]))
        Self.sync(controller, chat)
        #expect(!Self.lastRowIsVisible(controller), "reading above: the list stays")
        #expect(chat.hasNewMessages)
        chat.jumpToBottom()
        Self.sync(controller, chat)
        #expect(Self.lastRowIsVisible(controller))
        #expect(chat.isAtBottom && !chat.hasNewMessages)
    }

    @Test func aRowGrowingAboveTheViewportKeepsWhatTheUserReads() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: (0 ..< 200).map(Self.tool), reset: true))
        let (controller, window) = Self.host(chat)
        defer { window.close() }
        Self.sync(controller, chat)
        let table = controller.table
        let clip = controller.scroll.contentView
        clip.scroll(to: NSPoint(x: 0, y: table.rect(ofRow: 100).minY))
        controller.scroll.reflectScrolledClipView(clip)
        let anchorBefore = table.rect(ofRow: 102).minY - clip.bounds.minY
        let grownBefore = table.rect(ofRow: 90).height
        chat.toggleExpanded("tool:90")
        Self.sync(controller, chat)
        #expect(table.rect(ofRow: 90).height > grownBefore, "the expanded row was measured again")
        #expect(table.rect(ofRow: 102).minY - clip.bounds.minY == anchorBefore)
        chat.toggleExpanded("tool:101")
        Self.sync(controller, chat)
        #expect(
            table.rect(ofRow: 102).minY - clip.bounds.minY > anchorBefore,
            "a visible row growing pushes the rows under it down"
        )
    }

    /// The append budget (design §7): a long append goes into the table a few rows per turn, following the bottom
    /// each turn; rows appended below the view are drawn at an estimate and measured on later turns, moving nothing.
    @Test func aLongAppendGoesInAFewRowsPerTurnAndMeasuresLater() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: (0 ..< 50).map(Self.tool), reset: true))
        let (controller, window) = Self.host(chat)
        defer { window.close() }
        Self.sync(controller, chat)
        _ = await fixture.send(ChatTranscriptDelta(inserted: (100 ..< 140).map(Self.tool)))
        Self.sync(controller, chat)
        #expect(controller.shownCount == 50 + Limits.chatRowsPerInsert, "one turn's rows at once")
        #expect(Self.lastRowIsVisible(controller), "following at once")
        #expect(await Poll.until { controller.shownCount == 90 && controller.deferred.isEmpty }, "the rest later")
        window.layoutIfNeeded()
        #expect(Self.lastRowIsVisible(controller), "still following after the last turn")
        controller.scroll.contentView.scroll(to: NSPoint(x: 0, y: 100))
        controller.scroll.reflectScrolledClipView(controller.scroll.contentView)
        let anchor = controller.table.rect(ofRow: 10).minY - controller.scroll.contentView.bounds.minY
        _ = await fixture.send(ChatTranscriptDelta(inserted: (200 ..< 220).map(Self.tool)))
        Self.sync(controller, chat)
        #expect(
            controller.deferred.ids.count == Limits.chatRowsPerInsert, "below the view: none measured at once"
        )
        #expect(await Poll.until { controller.shownCount == 110 && controller.deferred.isEmpty })
        window.layoutIfNeeded()
        #expect(controller.table.rect(ofRow: 10).minY - controller.scroll.contentView.bounds.minY == anchor)
        #expect(!Self.lastRowIsVisible(controller), "reading above: the list stays")
    }
}
