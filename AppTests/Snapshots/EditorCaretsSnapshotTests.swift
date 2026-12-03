import AppKit
import CoreKit
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `e44c-*`) for step 44's multiple carets: three carets on three
/// lines, and three occurrences selected by Select Next Occurrence (a fourth left unselected). Light and dark; the
/// editor at the default code size and a large one (the UI text size does not scale the editor, as `e44a-*`). The
/// editor shows no UI text, so English only. Fakes only, fixed sample text.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorCaretsSnapshotTests {
    private static let editorSize = NSSize(width: 560, height: 200)
    private static let codeSizes: [(name: String, size: Double)] = [
        ("default", Layout.editorDefaultFontSize), ("large", 18),
    ]

    private static let sample = """
    struct Panel {
        let width = frame.width
        let height = frame.height
        let depth = frame.depth
        let title = "frame"
    }
    """

    /// A standalone editor showing `sample` at each code size and appearance, `arrange` setting up its carets.
    private func render(_ name: String, arrange: (NSTextView, EditorBuffer) -> Void) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for code in Self.codeSizes {
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let drawing = try #require(NSAppearance(named: appearance))
                let configuration = EditorConfiguration(
                    fontSize: code.size,
                    tabWidth: Layout.editorDefaultTabWidth,
                    language: .swift,
                    palette: EditorPaletteMapping.palette(theme: .kiteSky, appearance: drawing)
                )
                let buffer = EditorBuffer(text: Self.sample)
                let view = CodeEditorView(buffer: buffer, configuration: configuration)
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.editorSize)
                window.displayIfNeeded()
                let textView = try #require(window.contentView.flatMap(HostedEditor.firstTextView(in:)))
                window.makeFirstResponder(textView)
                arrange(textView, buffer)
                try await SnapshotRenderer.render(
                    window, name: "\(name)-\(code.name)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    /// Three carets after `let ` on the three `let … = frame.…` lines: a rectangular-style selection of `width`,
    /// `height`, `depth` collapsed to their starts with ←, as the keyboard does.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func threeCaretsOnThreeLines() async throws {
        try await render("e44c-carets") { textView, _ in
            let text = Self.sample as NSString
            let ranges = ["width", "height", "depth"].map { text.range(of: $0) }
            textView.setSelectedRanges(ranges.map { NSValue(range: $0) }, affinity: .downstream, stillSelecting: false)
            textView.doCommand(by: #selector(NSResponder.moveLeft(_:)))
        }
    }

    /// The caret in the first `frame`, then Select Next Occurrence three times: the word, then two more.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func occurrencesSelected() async throws {
        try await render("e44c-occurrences") { textView, buffer in
            let first = (Self.sample as NSString).range(of: "frame")
            textView.setSelectedRange(NSRange(location: first.location + 2, length: 0))
            for _ in 0 ..< 3 {
                #expect(buffer.selectNextOccurrence())
            }
        }
    }
}
