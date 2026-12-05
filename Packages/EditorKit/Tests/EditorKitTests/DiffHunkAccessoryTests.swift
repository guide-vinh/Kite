import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// Hunk header accessories in a real, never-shown window: one per hunk on screen, in the last column only, at the
/// visible trailing edge, glyphs only when the titles would cover the `@@` text.
@MainActor
struct DiffHunkAccessoryTests {
    /// Takes the keyboard, as a chip's button can.
    final class FocusableView: NSView {
        override var acceptsFirstResponder: Bool {
            true
        }
    }

    final class FakeAccessory: DiffHunkAccessory {
        let view: NSView = FocusableView()
        let fullWidth: CGFloat
        let compactWidth: CGFloat = 40
        var isCompact = false

        init(fullWidth: CGFloat) {
            self.fullWidth = fullWidth
        }
    }

    private static let width: CGFloat = 800

    private func document(hunks: Int, linesPerHunk: Int, heading: String = "") -> DiffDocument {
        let list = (0 ..< hunks).map { hunk -> GitDiffHunk in
            let start = hunk * linesPerHunk + 1
            let lines = (0 ..< linesPerHunk).map {
                GitDiffLine(kind: .addition, text: "line \(start + $0)", oldLineNumber: nil, newLineNumber: start + $0)
            }
            return GitDiffHunk(
                oldStart: start, oldCount: 0, newStart: start, newCount: linesPerHunk, heading: heading, lines: lines
            )
        }
        return DiffRowBuilder.document(hunks: list, language: .plainText)
    }

    private func hosted(
        _ handle: DiffViewHandle, style: DiffViewStyle
    ) -> (controller: DiffLinesController, window: NSWindow) {
        let controller = DiffLinesController(
            handle: handle, style: style, configuration: DiffLinesControllerTests.configuration
        )
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 400), styleMask: [.titled],
            backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.container
        window.contentView?.layoutSubtreeIfNeeded()
        return (controller, window)
    }

    private func install(_ handle: DiffViewHandle, fullWidth: CGFloat) -> () -> [Int: FakeAccessory] {
        var made: [Int: FakeAccessory] = [:]
        handle.hunkAccessories = { index in
            let accessory = FakeAccessory(fullWidth: fullWidth)
            made[index] = accessory
            return accessory
        }
        return { made }
    }

    @Test func onlyHunksOnScreenGetOneAtTheTrailingEdge() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let made = install(handle, fullWidth: 200)
        let (controller, window) = hosted(handle, style: .unified)
        defer { window.close() }
        let view = try #require(controller.columns.last?.view)
        #expect(Set(view.accessories.keys) == [0])
        let accessory = try #require(made()[0])
        #expect(!accessory.isCompact)
        #expect(accessory.view.superview === view)
        #expect(accessory.view.frame.maxX == view.visibleRect.maxX)
        #expect(accessory.view.frame.width == 200)
        #expect(accessory.view.frame.minY == 0)
    }

    @Test func splitPutsThemInTheNewColumnOnly() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 2, linesPerHunk: 3)
        _ = install(handle, fullWidth: 120)
        let (controller, window) = hosted(handle, style: .split)
        defer { window.close() }
        #expect(controller.columns.first?.view.accessories.isEmpty == true)
        #expect(try Set(#require(controller.columns.last?.view.accessories.keys)) == [0, 1])
    }

    @Test func titlesThatWouldCoverTheTextBecomeGlyphs() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 1, linesPerHunk: 3, heading: String(repeating: "long heading ", count: 8))
        let made = install(handle, fullWidth: 500)
        let (controller, window) = hosted(handle, style: .unified)
        defer { window.close() }
        let view = try #require(controller.columns.last?.view)
        let accessory = try #require(made()[0])
        #expect(accessory.isCompact)
        #expect(accessory.view.frame.width == accessory.compactWidth)
        let layout = try #require(view.headerLayout(ofRow: 0))
        let line = view.headerLine(view.renderer.line(for: view.column.rows[0], at: 0), fitting: layout)
        let drawn = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        #expect(drawn <= accessory.view.frame.minX, "drawn \(drawn), chips at \(accessory.view.frame), \(layout)")
    }

    @Test func newDocumentOrNoFactoryDropsThem() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 2, linesPerHunk: 3)
        _ = install(handle, fullWidth: 120)
        let (controller, window) = hosted(handle, style: .unified)
        defer { window.close() }
        let view = try #require(controller.columns.last?.view)
        let first = try #require(view.accessories[0])
        handle.document = document(hunks: 1, linesPerHunk: 3)
        #expect(first.view.superview == nil)
        #expect(Set(view.accessories.keys) == [0])
        handle.hunkAccessories = nil
        #expect(view.accessories.isEmpty)
        #expect(view.subviews.isEmpty)
    }

    /// A chip that had the keyboard goes with its document (the diff reloads after Stage Hunk): the keyboard stays in
    /// the diff, not on the window.
    @Test func keyboardInARemovedAccessoryReturnsToTheColumn() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 2, linesPerHunk: 3)
        _ = install(handle, fullWidth: 120)
        let (controller, window) = hosted(handle, style: .unified)
        defer { window.close() }
        let view = try #require(controller.columns.last?.view)
        let chip = try #require(view.accessories[1]?.view)
        #expect(window.makeFirstResponder(chip))
        handle.document = document(hunks: 1, linesPerHunk: 3)
        #expect(window.firstResponder === view)
    }

    @Test func keyboardElsewhereIsLeftAlone() {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 2, linesPerHunk: 3)
        _ = install(handle, fullWidth: 120)
        let (_, window) = hosted(handle, style: .unified)
        defer { window.close() }
        let other = FocusableView()
        window.contentView?.addSubview(other)
        #expect(window.makeFirstResponder(other))
        handle.document = document(hunks: 1, linesPerHunk: 3)
        #expect(window.firstResponder === other)
    }

    @Test func currentHunkFollowsNavigation() {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (controller, window) = hosted(handle, style: .unified)
        defer { window.close() }
        #expect(controller.columns.count == 1) // Keeps the controller, the handle's (weak) observer, alive.
        #expect(handle.currentHunk == 0)
        handle.goToHunk(.next)
        #expect(handle.currentHunk == 1)
    }
}
