import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The sidebar's segmented control spans the sidebar width (inside its 12 pt side padding) with equal segments, and
/// choosing a segment changes the tab.
@MainActor
struct SidebarTabPickerTests {
    /// Room a segment keeps around its label (both sides together; the 190 pt render shows ~5 pt each side).
    private static let segmentLabelPadding: CGFloat = 8

    private final class SelectionBox {
        var tab: SidebarTab = .files
    }

    private func segmentedControl(in view: NSView) -> NSSegmentedControl? {
        if let control = view as? NSSegmentedControl {
            return control
        }
        for subview in view.subviews {
            if let control = segmentedControl(in: subview) {
                return control
            }
        }
        return nil
    }

    @Test(arguments: [Layout.sidebarMinWidth, Layout.sidebarDefaultWidth])
    func spansTheSidebarWidthWithEqualSegments(width: Double) throws {
        let box = SelectionBox()
        let picker = SidebarTabPicker(
            selection: Binding(get: { box.tab }, set: { box.tab = $0 }),
            filesTitle: "Tệp",
            changesTitle: "Thay đổi (9)"
        )
        let window = HostingWindowFactory.makeWindow(with: picker, size: NSSize(width: width, height: 60))
        defer { window.close() }
        window.layoutIfNeeded()
        let content = try #require(window.contentView)
        let control = try #require(segmentedControl(in: content))

        let insets = Layout.sidebarSegmentedInsets
        #expect(abs(control.frame.width - (width - insets.leading - insets.trailing)) <= 1)
        #expect(control.segmentDistribution == .fillEqually)
        #expect(control.label(forSegment: 1) == "Thay đổi (9)")
        #expect(control.selectedSegment == 0)
        // The longest label fits its half (segment padding allowed for), so it does not truncate.
        let font = try #require(control.font)
        let labelWidth = ("Thay đổi (9)" as NSString).size(withAttributes: [.font: font]).width
        #expect(labelWidth + Self.segmentLabelPadding <= control.frame.width / 2)

        control.selectedSegment = 1
        control.sendAction(control.action, to: control.target)
        #expect(box.tab == .changes)
    }
}
