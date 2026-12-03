import AppKit
@testable import Kite
import Testing

/// Floating Glass shell edges in a hosted project window (brief 27 round 2, piece 1 fix round 1):
/// - F4: the gutter around the main panel's top row (above it and beside the row) moves the window
///   (`WindowDragView`), below the row it does not;
/// - F5: without tabs the main panel's top row is its tab band (piece C), not the glass;
/// - F6: the gutter is the same on every side of the main panel, and both dividers keep their resize hit area.
@MainActor
struct FloatingShellEdgesTests {
    /// Allowed difference between a frame edge and the expected value (pixel rounding).
    private static let tolerance: CGFloat = 1
    /// How far a divider is moved.
    private static let moveDistance: CGFloat = 40
    /// How far below the top row the "not a drag area" probe sits.
    private static let belowRowOffset: CGFloat = 20
    private static let gutter = Layout.panelGutter

    // MARK: F4

    @Test(arguments: [true, false]) func gutterAroundTheTopRowDragsTheWindow(opensFile: Bool) async throws {
        let harness = try await TopRowHarness.make(opensFile: opensFile)
        let geometry = try #require(TitlebarGeometry(window: harness.window))
        let panel = try harness.mainPanelFrame()
        let band = try #require(harness.panelDragBands().first)
        #expect(harness.panelDragBands().count == 1)
        let rowMidY = panel.maxY - geometry.rowHeight / 2
        let points = [
            NSPoint(x: panel.midX, y: panel.maxY + Self.gutter / 2), // Above the panel.
            NSPoint(x: panel.minX - Self.gutter / 2, y: rowMidY), // Leading gutter beside the row.
            NSPoint(x: panel.maxX + Self.gutter / 2, y: rowMidY), // Trailing gutter beside the row.
        ]
        for point in points {
            let hit = harness.hit(at: point)
            #expect(hit === band.view, "\(point): \(String(describing: hit))")
            #expect(hit?.mouseDownCanMoveWindow == true)
        }
        // Below the title-bar row the gutter is plain shell (no window drag from the side of the editor).
        let below = NSPoint(x: panel.maxX + Self.gutter / 2, y: panel.maxY - geometry.rowHeight - Self.belowRowOffset)
        #expect(!(harness.hit(at: below) is WindowDragView))
        await harness.close()
    }

    // MARK: F5

    /// Floating Glass piece C (spec §2 empty states): with no tab open the editor keeps its tab band, so the top row is
    /// the band (`TabStripBackground`), not the glass and not the panel surface under it.
    @Test(.tags(.rendering), .runsRendering) func withoutTabsTheTopRowIsTheTabBand() async throws {
        let harness = try await TopRowHarness.make(opensFile: false)
        let window = harness.window
        let geometry = try #require(TitlebarGeometry(window: window))
        let panel = try harness.mainPanelFrame()
        let panelTop = window.frame.height - panel.maxY // From the content view's top-left corner.
        let row = CGPoint(x: panel.midX, y: panelTop + geometry.rowHeight / 2)
        let reference = HostingWindowFactory.makeWindow(
            with: Palette(theme: .kiteSky).tabStripBackground, size: NSSize(width: 40, height: 40), appearance: .aqua
        )
        defer { reference.close() }
        let probe = CGPoint(x: 20, y: 20)
        _ = await Poll.until { PixelProbe.color(in: reference, at: probe) != nil }
        let band = try #require(PixelProbe.color(in: reference, at: probe))
        let same = await Poll.until { PixelProbe.matches(PixelProbe.color(in: window, at: row), band) }
        #expect(same, "row \(String(describing: PixelProbe.color(in: window, at: row))) vs band \(band)")
        await harness.close()
    }

    // MARK: F6

    @Test func gutterIsTheSameOnEverySideOfTheMainPanel() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = harness.window
        let panel = try harness.mainPanelFrame()
        let divider = try Self.dividerFrame(of: Self.columnSplit(in: harness))
        // Leading: from the column divider (zero thick; the main column starts at it, the gutter is the shell).
        #expect(abs(panel.minX - divider.minX - Self.gutter) <= Self.tolerance, "\(panel) after \(divider)")
        #expect(abs(window.frame.width - panel.maxX - Self.gutter) <= Self.tolerance)
        #expect(abs(window.frame.height - panel.maxY - Self.gutter) <= Self.tolerance)
        await harness.close()
    }

    /// The column divider keeps its resize hit area: the window's hit test at it reaches the split view itself (not
    /// a panel or a drag band), and a divider move there resizes the sidebar. (A synthesized
    /// mouse drag does not run `NSSplitView`'s tracking loop in the test host, so the move is made through the split.)
    @Test func columnDividerStillResizesTheSidebar() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let split = try Self.columnSplit(in: harness)
        let divider = try Self.dividerFrame(of: split)
        #expect(harness.hit(at: NSPoint(x: divider.midX, y: divider.midY)) === split)
        let sidebar = split.arrangedSubviews[0]
        let wanted = sidebar.frame.width + Self.moveDistance
        split.setPosition(wanted, ofDividerAt: 0)
        #expect(await Poll.until { abs(sidebar.frame.width - wanted) <= Self.tolerance })
        let layout = harness.workspace.layout
        #expect(await Poll.until { abs(layout.sidebarWidth - Double(wanted)) <= Double(Self.tolerance) })
        await harness.close()
    }

    /// The divider between the floating panels (in the middle of their gap) keeps its hit area, and a move there
    /// resizes the terminal panel.
    @Test func panelDividerStillResizesTheTerminalPanel() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let split = try #require(harness.views(of: LayoutNotifyingSplitView.self).first?.view)
        let divider = try Self.dividerFrame(of: split)
        #expect(harness.hit(at: NSPoint(x: divider.midX, y: divider.midY)) === split)
        let bottom = split.arrangedSubviews[1]
        let wanted = bottom.frame.height + Self.moveDistance
        split.setPosition(split.bounds.height - split.dividerThickness - wanted, ofDividerAt: 0)
        #expect(await Poll.until { abs(bottom.frame.height - wanted) <= Self.tolerance })
        let layout = harness.workspace.layout
        #expect(await Poll.until { abs(layout.bottomPanelHeight - Double(wanted)) <= Double(Self.tolerance) })
        await harness.close()
    }

    // MARK: Helpers

    /// The vertical `sidebar | main area` split view (an ancestor of the floating panels).
    private static func columnSplit(in harness: TopRowHarness) throws -> NSSplitView {
        var current = try #require(harness.views(of: FloatingPanelView.self).first?.view).superview
        while let view = current {
            if let split = view as? NSSplitView, split.isVertical {
                return split
            }
            current = view.superview
        }
        throw ShellEdgesError.noColumnSplit
    }

    /// The first divider of `split` in window coordinates.
    private static func dividerFrame(of split: NSSplitView) throws -> NSRect {
        let first = try #require(split.arrangedSubviews.first).frame
        let rect = split.isVertical
            ? NSRect(x: first.maxX, y: 0, width: split.dividerThickness, height: split.bounds.height)
            : NSRect(
                x: 0,
                y: split.isFlipped ? first.maxY : first.minY - split.dividerThickness,
                width: split.bounds.width,
                height: split.dividerThickness
            )
        return split.convert(rect, to: nil)
    }

    private enum ShellEdgesError: Error {
        case noColumnSplit
    }
}
