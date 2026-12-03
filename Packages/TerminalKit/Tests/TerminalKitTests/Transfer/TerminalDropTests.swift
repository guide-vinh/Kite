import AppKit
@testable import TerminalKit
import Testing

/// W2 on both engines, through the view's drag-destination methods: files from Finder or Kite's tree type their
/// escaped paths as a paste (bracketed when the program asked), text types as text, the highlight shows only for a drag
/// the terminal takes, the drop puts focus in the terminal, and a tab whose shell is not running takes nothing.
@MainActor
struct TerminalDropTests {
    private static let files = [URL(filePath: "/tmp/My Shots/shot 1.png"), URL(filePath: "/tmp/notes.md")]
    private static let typedFiles = Array(#"/tmp/My\ Shots/shot\ 1.png /tmp/notes.md "#.utf8)

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func droppedFilesTypeTheirEscapedPaths(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        TransferPasteboard.write(fileURLs: Self.files, name: "shot 1.png", to: harness.pasteboard)
        let result = harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard))
        #expect(result.hover == .copy)
        #expect(result.highlighted)
        #expect(result.accepted)
        #expect(!harness.transfer.isHighlighted, "the highlight goes with the drop")
        #expect(harness.bytes == Self.typedFiles)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func dropIsBracketedWhenTheProgramAsked(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.enableBracketedPaste()
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        #expect(harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard)).accepted)
        #expect(harness.bytes == TransferEngineHarness.bracketStart + Self.typedFiles + TransferEngineHarness
            .bracketEnd)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func droppedTextTypesAsText(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.pasteboard.setString("git status", forType: .string)
        #expect(harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard)).accepted)
        #expect(harness.bytes == Array("git status".utf8))
    }

    /// Text from inside Kite counts only from a text view (the editor); a rail tile carries its path as plain text.
    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func inAppTextOnlyFromATextView(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.pasteboard.setString("/a/project", forType: .string)
        let rail = harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard, source: NSObject()))
        #expect(rail.hover == [] && !rail.highlighted && !rail.accepted)
        let editor = harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard, source: NSTextView()))
        #expect(editor.accepted)
        #expect(harness.bytes == Array("/a/project".utf8))
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func anImageAloneGetsNoHighlightAndTypesNothing(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        TransferPasteboard.writeImage(to: harness.pasteboard)
        let result = harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard))
        #expect(result.hover == [] && !result.highlighted && !result.accepted)
        #expect(harness.bytes.isEmpty)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func exitedTabIgnoresTheDrop(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.transfer.isAccepting = { false }
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        let result = harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard))
        #expect(result.hover == [] && !result.highlighted && !result.accepted)
        #expect(harness.bytes.isEmpty)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func dragLeavingRemovesTheHighlight(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        let info = FakeDraggingInfo(pasteboard: harness.pasteboard)
        #expect(harness.view.draggingEntered(info) == .copy)
        #expect(harness.transfer.isHighlighted)
        harness.view.draggingExited(info)
        #expect(!harness.transfer.isHighlighted)
        #expect(harness.bytes.isEmpty)
    }

    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func dropPutsFocusInTheTerminal(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        harness.window.makeFirstResponder(nil)
        #expect(harness.window.firstResponder !== harness.view)
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        #expect(harness.drop(FakeDraggingInfo(pasteboard: harness.pasteboard)).accepted)
        #expect(harness.window.firstResponder === harness.view)
    }

    /// The highlight never takes a click: a point inside it hit-tests to the terminal (or what lies under it).
    @Test(arguments: TransferEngineHarness.Engine.allCases)
    func highlightNeverTakesAClick(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        _ = harness.view.draggingEntered(FakeDraggingInfo(pasteboard: harness.pasteboard))
        let centre = NSPoint(x: harness.view.bounds.midX, y: harness.view.bounds.midY)
        let hit = harness.view.hitTest(harness.view.convert(centre, to: harness.view.superview))
        #expect(hit !== harness.transfer.highlightView)
    }

    /// Step 50 X4b: the highlight lies in the content padding around the terminal, in its superview, and paints
    /// nothing over the terminal's frame (its cells); it moves with the view into another superview.
    @Test(.tags(.rendering), .runsRendering, arguments: TransferEngineHarness.Engine.allCases)
    func highlightIsDrawnAroundTheTerminalNeverOverItsCells(engine: TransferEngineHarness.Engine) throws {
        let harness = try TransferEngineHarness(engine)
        let container = NSView(frame: harness.view.frame.insetBy(dx: -16, dy: -12))
        harness.window.contentView = container
        harness.view.frame.origin = CGPoint(x: 16, y: 12)
        container.addSubview(harness.view)
        TransferPasteboard.write(fileURLs: Self.files, to: harness.pasteboard)
        #expect(harness.view.draggingEntered(FakeDraggingInfo(pasteboard: harness.pasteboard)) == .copy)
        let highlight = harness.transfer.highlightView
        #expect(highlight.superview === container)
        let outset = TerminalTransferLayout.highlightOutset
        #expect(highlight.frame == harness.view.frame.insetBy(dx: -outset, dy: -outset))
        #expect(highlight.convert(highlight.cellArea, to: container) == harness.view.frame)
        #expect(outset >= TerminalTransferLayout.highlightBorderWidth + 1, "the edge stays 1 pt clear of column 0")
        #expect(outset < TerminalFailureMarkLayout.barInset, "and clear of the failed-command bars")
        let pixels = try Self.paintedPixels(of: highlight)
        #expect(pixels.inside == 0, "nothing is painted over the cells")
        #expect(pixels.band > 0, "the edge shows in the padding")
        harness.view.removeFromSuperview()
        #expect(highlight.superview == nil, "it leaves with the view")
    }

    /// The highlight's own drawing at 2×: painted pixels inside its cell area and in the band around it.
    private static func paintedPixels(of view: TerminalDropHighlightView) throws -> (inside: Int, band: Int) {
        let scale = 2
        let bitmap = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(view.bounds.width) * scale,
            pixelsHigh: Int(view.bounds.height) * scale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ))
        bitmap.size = view.bounds.size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let inner = view.cellArea
        var inside = 0, band = 0
        for y in 0 ..< bitmap.pixelsHigh {
            for x in 0 ..< bitmap.pixelsWide {
                guard let alpha = bitmap.colorAt(x: x, y: y)?.alphaComponent, alpha > 0 else {
                    continue
                }
                // Bitmap rows go top-down; the view is not flipped.
                let point = CGPoint(
                    x: (CGFloat(x) + 0.5) / CGFloat(scale),
                    y: view.bounds.height - (CGFloat(y) + 0.5) / CGFloat(scale)
                )
                if inner.contains(point) {
                    inside += 1
                } else {
                    band += 1
                }
            }
        }
        return (inside, band)
    }
}
