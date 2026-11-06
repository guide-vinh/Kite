import AppKit
import CoreKit
@testable import EditorKit
import Testing

/// The AppKit diff view in a real (off-screen) window.
@MainActor
struct DiffLinesControllerTests {
    private static let color = TerminalColor(rgb: 0x808080)

    private static var configuration: DiffViewConfiguration {
        DiffViewConfiguration(
            fontName: nil, fontSize: 12.5, tabWidth: 4,
            metrics: DiffMetrics(
                rowHeight: 19, hunkRowHeight: 24, barWidth: 3, numberColumnWidth: 36, numberTrailingInset: 8,
                signColumnWidth: 20, emphasisRadius: 3, trailingInset: 16, numberFontSize: 11.5, hunkFontSize: 11.5
            ),
            syntax: SyntaxPalette(
                background: color, foreground: color, selection: color, currentLine: color, lineNumber: color,
                lineNumberCurrent: color, gutterBackground: color, insertionPoint: color, keyword: color,
                string: color, comment: color, number: color, type: color, function: color, punctuation: color
            ),
            colors: DiffPalette(
                addedBackground: color, removedBackground: color, addedEmphasis: color, removedEmphasis: color,
                addedText: color, removedText: color, gutterAdded: color, gutterRemoved: color,
                hunkBackground: color, hunkText: color, filler: color, separator: color
            )
        )
    }

    private func document(hunks: Int, linesPerHunk: Int) -> DiffDocument {
        let list = (0 ..< hunks).map { hunk -> GitDiffHunk in
            let start = hunk * linesPerHunk + 1
            let lines = (0 ..< linesPerHunk).map { line -> GitDiffLine in
                let kind: GitDiffLineKind = line % 3 == 0 ? .addition : .context
                return GitDiffLine(
                    kind: kind, text: "line \(start + line) needle",
                    oldLineNumber: kind == .addition ? nil : start + line, newLineNumber: start + line
                )
            }
            return GitDiffHunk(
                oldStart: start, oldCount: linesPerHunk, newStart: start, newCount: linesPerHunk,
                heading: "", lines: lines
            )
        }
        return DiffRowBuilder.document(hunks: list, language: .plainText)
    }

    private func hosted(
        _ handle: DiffViewHandle, style: DiffViewStyle = .unified
    ) -> (controller: DiffLinesController, window: NSWindow) {
        let controller = DiffLinesController(handle: handle, style: style, configuration: Self.configuration)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 800, height: 400),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        window.contentView = controller.container
        window.contentView?.layoutSubtreeIfNeeded()
        return (controller, window)
    }

    @Test func hunkNavigationMovesToEachHeaderAndStopsAtTheEnd() {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        handle.goToHunk(.next)
        #expect(controller.topRow == 61)
        handle.goToHunk(.next)
        // The last hunk may not reach the top, but it is where navigation stands now.
        let bottom = controller.topRow
        handle.goToHunk(.next)
        #expect(controller.topRow == bottom)
        handle.goToHunk(.previous)
        #expect(controller.topRow == 61)
        handle.goToHunk(.previous)
        #expect(controller.topRow == 0)
    }

    @Test func newDocumentKeepsTheScrollOffset() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        handle.goToHunk(.next)
        let before = try #require(controller.columns.first).scrollOrigin
        handle.document = document(hunks: 3, linesPerHunk: 60)
        #expect(try #require(controller.columns.first).scrollOrigin == before)
    }

    @Test func aShorterDocumentClampsTheOffset() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        handle.goToHunk(.next)
        handle.document = document(hunks: 1, linesPerHunk: 2)
        #expect(try #require(controller.columns.first).scrollOrigin.y == 0)
    }

    @Test func splitColumnsScrollTogether() {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (controller, window) = hosted(handle, style: .split)
        defer { window.close() }
        #expect(controller.columns.count == 2)
        controller.columns[0].scroll(to: CGPoint(x: 0, y: 200))
        #expect(controller.columns[1].scrollOrigin.y == 200)
    }

    @Test func theScrollPositionSurvivesTheViewGoingAway() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 3, linesPerHunk: 60)
        let (first, window) = hosted(handle)
        handle.goToHunk(.next)
        let origin = try #require(first.columns.first).scrollOrigin
        first.detach()
        window.close()
        let (second, other) = hosted(handle)
        defer { other.close() }
        #expect(try #require(second.columns.first).scrollOrigin == origin)
    }

    @Test func aHugeDocumentDrawsOnlyWhatIsVisible() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 200, linesPerHunk: 100)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        let view = try #require(controller.columns.first).view
        #expect(view.column.rows.count > 20000)
        let rect = view.visibleRect
        let image = try #require(view.bitmapImageRepForCachingDisplay(in: rect))
        view.cacheDisplay(in: rect, to: image)
        #expect(view.drawnRowCount > 0)
        #expect(view.drawnRowCount < 60)
    }

    /// What opening or refreshing costs the main thread once the rows are built: the view takes the finished value.
    @Test func showingTwentyThousandRowsIsCheap() {
        let handle = DiffViewHandle()
        let (controller, window) = hosted(handle)
        defer { window.close() }
        let document = document(hunks: 200, linesPerHunk: 100)
        let elapsed = ContinuousClock().measure {
            handle.document = document
            controller.container.layoutSubtreeIfNeeded()
        }
        Swift.print("diff view: showing \(document.unified.rows.count) rows took \(elapsed) on the main thread")
        #expect(elapsed < .milliseconds(50))
    }

    @Test func findClientMapsMatchesToRows() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 2, linesPerHunk: 60)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        let view = try #require(controller.columns.first).view
        let text = view.string as NSString
        let match = text.range(of: "line 90 needle")
        let rects = try #require(view.rects(forCharacterRange: match))
        #expect(rects.count == 1)
        let row = view.column.row(containing: match.location)
        #expect(rects[0].rectValue.minY == view.geometry.top(ofRow: row))
        view.scrollRangeToVisible(match)
        #expect(view.visibleRect.intersects(rects[0].rectValue))
        view.selectedRanges = [NSValue(range: match)]
        #expect(view.selectedText == "line 90 needle")
    }

    @Test func aFindActionShowsTheFindBar() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 1, linesPerHunk: 10)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        handle.perform(.showFindInterface)
        #expect(try #require(controller.columns.first).scrollView.isFindBarVisible)
    }

    @Test func clickingAtAPointFindsTheOffset() throws {
        let handle = DiffViewHandle()
        handle.document = document(hunks: 1, linesPerHunk: 10)
        let (controller, window) = hosted(handle)
        defer { window.close() }
        let view = try #require(controller.columns.first).view
        let row = 2
        let offset = view.offset(at: NSPoint(x: 0, y: view.geometry.top(ofRow: row) + 2))
        #expect(offset == view.column.rowOffsets[row])
    }
}
