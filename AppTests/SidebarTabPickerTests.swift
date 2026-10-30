import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The sidebar's segmented control spans the sidebar width (inside its 12 pt side padding) with Files and Changes
/// sized by their labels and a fixed-width Search segment, and choosing a segment changes the tab.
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
    func spansTheSidebarWidthWithRoomForEveryLabel(width: Double) throws {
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
        #expect(control.segmentCount == 3)
        #expect(control.label(forSegment: 1) == "Thay đổi (9)")
        #expect(control.selectedSegment == 0)
        // Search is a fixed-width magnifying glass with its title as tooltip.
        #expect(control.label(forSegment: 2)?.isEmpty ?? true)
        #expect(control.image(forSegment: 2) != nil)
        #expect(control.width(forSegment: 2) == Layout.sidebarSearchSegmentWidth)
        #expect(control.toolTip(forSegment: 2) == String(localized: "search.tab", table: "Search"))
        // Files and Changes share the rest in proportion to their labels: both labels (segment padding allowed for)
        // fit in the room Search leaves, so neither truncates.
        #expect(control.segmentDistribution == .fillProportionally)
        let font = try #require(control.font)
        let labelsWidth = ["Tệp", "Thay đổi (9)"]
            .map { ($0 as NSString).size(withAttributes: [.font: font]).width + Self.segmentLabelPadding }
            .reduce(0, +)
        #expect(labelsWidth <= control.frame.width - Layout.sidebarSearchSegmentWidth)

        control.selectedSegment = 1
        control.sendAction(control.action, to: control.target)
        #expect(box.tab == .changes)
        control.selectedSegment = 2
        control.sendAction(control.action, to: control.target)
        #expect(box.tab == .search)
    }
}
