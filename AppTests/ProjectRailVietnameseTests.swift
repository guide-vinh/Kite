import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The rail's and the switcher's texts follow the view's `\.locale`, not the process's language (VIRAIL, as VIGIT did
/// for the git panel): each view is hosted with a Vietnamese locale while the test process runs in English, and an
/// assistive app must find the Vietnamese text. Each expected value differs from its English one.
@MainActor
@Suite(.serialized)
struct ProjectRailVietnameseTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let windowSize = NSSize(width: 360, height: 320)
    private static let url = URL(filePath: "/Developer/kite-site", directoryHint: .isDirectory)

    private func item(head: GitHeadDisplay?, changes: Int = 0, terminal: Bool = false) -> ProjectRailItem {
        ProjectRailItem(
            url: Self.url, snapshot: ProjectRailSnapshot(head: head, changedFileCount: changes),
            terminal: ProjectTerminalStatus(isTerminalRunning: terminal, claude: terminal ? .running : .none)
        )
    }

    private func row(_ item: ProjectRailItem) -> ProjectRailRowContent {
        ProjectRailRowContent(item: item, isCurrent: false, isHovered: false, isPressed: false, isFocused: false)
    }

    private func expectShown(
        _ text: String, in view: some View, sourceLocation: SourceLocation = #_sourceLocation
    ) async {
        let content = view
            .environment(\.locale, Self.vietnamese)
            .environment(\.palette, Palette(theme: .kiteSky))
            .frame(width: Self.windowSize.width)
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize)
        window.orderFront(nil)
        defer { window.close() }
        let found = await AccessibilityElementFinder.element(showing: text, in: window)
        #expect(found != nil, "“\(text)” is on screen", sourceLocation: sourceLocation)
    }

    @Test func theHeaderCountsInVietnamese() async {
        await expectShown("Dự án, 6 đang mở", in: ProjectRailHeaderView(openCount: 6))
    }

    @Test func theRowSaysTheDetachedHeadAndTheChangesInVietnamese() async {
        let detached = item(head: .detached(shortID: "1a2b3c4"))
        await expectShown(
            "Tách rời tại 1a2b3c4",
            in: row(detached)
        )
        let dirty = item(head: .branch(name: "main"), changes: 3)
        await expectShown(
            "main · 3 thay đổi",
            in: row(dirty)
        )
    }

    @Test func thePopoverStatusLinesAreInVietnamese() async {
        let busy = item(head: .detached(shortID: "1a2b3c4"), changes: 12, terminal: true)
        let popover = ProjectRailPopoverView(item: busy, isCurrent: true, shortcutSlot: nil)
        let lines = ["Tách rời tại 1a2b3c4", "12 thay đổi chưa commit", "Terminal đang chạy", "Claude đang chạy"]
        for line in lines {
            await expectShown(line, in: popover)
        }
    }
}
