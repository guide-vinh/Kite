import AppKit
@testable import Kite
import SwiftUI
import Testing

/// A sidebar list, set up as the Changes lists set it up, starts a row's content `Layout.sidebarListContentInset`
/// from its leading edge at every text size: the column the "This session" notices' icons share with the rows'
/// status letters (G2-C).
@MainActor
struct SidebarListContentInsetTests {
    @Test(arguments: [UITextSize.medium, .extraLarge])
    func rowContentStartsAtTheSharedInset(size: UITextSize) async throws {
        let scale = size.scale
        let probe = NSView()
        let list = List {
            Color.clear
                .frame(maxWidth: .infinity, minHeight: scale.length(Layout.changeRowHeight))
                .background(FrameProbe(view: probe))
                .listRowInsets(Layout.sidebarRowInsets)
        }
        .listStyle(.sidebar)
        .environment(\.sidebarRowSize, .small)
        .environment(\.uiScale, scale)
        let window = HostingWindowFactory.makeWindow(
            with: list,
            size: NSSize(width: Layout.sidebarDefaultWidth, height: Layout.windowMinHeight.base)
        )
        defer { window.close() }
        _ = await Poll.until {
            window.layoutIfNeeded()
            return probe.frame.width > 0
        }
        let leading = probe.convert(probe.bounds, to: nil).minX
        #expect(leading == Layout.sidebarListContentInset, "row content starts at \(leading)")
    }
}
