import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in timing evidence (`KITE_PERF_TESTS=1`; not part of `make test`) for the Chat list's append budget (design §7,
/// Lead note b): the main-thread time of applying a 20-item append while following the bottom — the view model's
/// delta, then each turn of the list's insert (measuring, layout, display) — in a real window over 200 rows (text and
/// tool rows), 30 rounds; the worst turn of each append counts. Writes median and max to `KITE_TIMING_OUT` and
/// expects the max under 16 ms.
@MainActor
struct ChatAppendBudgetTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    private static let rounds = 30
    private static let batch = 20
    private static let budget = Duration.milliseconds(16)

    private static func item(_ index: Int) -> ChatItem {
        guard index.isMultiple(of: 3) else {
            return ChatItem(id: "text:\(index)", kind: .assistantText(markdown: """
            Step \(index): checked the gauge at size \(index) and the arc stays **inside** the frame; \
            the stroke is inset by half the line width, so nothing is clipped at the top.
            """))
        }
        return ChatItem(id: "tool:\(index)", kind: .toolCall(ChatToolCall(
            id: "\(index)", name: "Bash", summary: "swift test --filter GaugeTests \(index)", status: .ok,
            resultPreview: "14 tests passed"
        )))
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run")) func twentyItemAppendsStayInBudget() async throws {
        let fixture = ChatViewModelFixture()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        chat.apply(ChatTranscriptDelta(inserted: (0 ..< 200).map(Self.item), reset: true))
        let controller = ChatListController(chat: chat, environment: ChatRowEnvironment(
            palette: Palette(theme: .kiteSky), scale: UITextSize.medium.scale, locale: Locale(identifier: "en"),
            codeFont: Font(NSFont.monospacedSystemFont(ofSize: 12, weight: .regular))
        ))
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 700), styleMask: [.titled], backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        window.contentView = controller.scroll
        window.layoutIfNeeded()
        controller.update(chat: chat, environment: controller.environment)
        window.layoutIfNeeded()
        var times: [Duration] = []
        var parts: [[Duration]] = []
        for round in 0 ..< Self.rounds {
            let first = 200 + round * Self.batch
            let delta = ChatTranscriptDelta(inserted: (first ..< first + Self.batch).map(Self.item))
            // The first turn (the view model's delta and the list's update), then each later turn the list takes for
            // the rest of the append, run here one after another (its own task is cancelled first).
            let start = ContinuousClock.now
            chat.apply(delta)
            controller.update(chat: chat, environment: controller.environment)
            window.displayIfNeeded()
            var turns = [ContinuousClock.now - start]
            controller.insertingTask?.cancel()
            controller.insertingTask = nil
            while controller.shownCount < chat.items.count {
                let turn = ContinuousClock.now
                controller.insertNewRows(followingBottom: controller.isAtBottom)
                window.displayIfNeeded()
                turns.append(ContinuousClock.now - turn)
            }
            times.append(turns.max() ?? .zero)
            parts.append(turns)
            await Task.yield()
        }
        let sorted = times.sorted()
        let median = sorted[sorted.count / 2]
        let maximum = sorted[sorted.count - 1]
        let report = "chat append \(Self.batch) items x \(Self.rounds): median \(median.inMilliseconds) ms, "
            + "max \(maximum.inMilliseconds) ms, all \(times.map { Int($0.inMilliseconds.rounded()) })\n"
            + "turns per append \(parts.map { $0.map { Int($0.inMilliseconds.rounded()) } })\n"
        if let path = ProcessInfo.processInfo.environment["KITE_TIMING_OUT"] {
            try Data(report.utf8).write(to: URL(filePath: path))
        }
        #expect(chat.isAtBottom, "the list followed the bottom")
        #expect(maximum < Self.budget, "\(report)")
        chat.close()
    }
}
