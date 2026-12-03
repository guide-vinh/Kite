import AppKit
import CoreKit
@testable import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `e44d-*`) for step 44's code folding: one region folded (its
/// placeholder after the header, a right chevron) and the others open with their markers shown as while the pointer
/// is over the gutter; and Fold All (only the folded markers, which always show). Light and dark; the editor at the
/// default code size and a large one (the UI text size does not scale the editor, as `e44a-*`). The editor shows no
/// UI text, so English only. Fakes only, fixed sample text.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorFoldingSnapshotTests {
    private static let editorSize = NSSize(width: 560, height: 260)
    private static let codeSizes: [(name: String, size: Double)] = [
        ("default", Layout.editorDefaultFontSize), ("large", 18),
    ]

    private static let sample = """
    struct Panel {
        var width = 320
        func layout() {
            let frame = bounds.insetBy(dx: 8, dy: 8)
            content.frame = frame
        }
        func render(into canvas: Canvas) {
            canvas.fill(background)
            canvas.stroke(border)
        }
    }
    let panel = Panel()
    """

    /// A standalone editor showing `sample` at each code size and appearance; `arrange` folds through the buffer.
    private func render(
        _ name: String,
        hovered: Bool,
        arrange: (EditorTextView, EditorBuffer) -> Void
    ) async throws {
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
                let textView = try #require(
                    window.contentView.flatMap(HostedEditor.firstTextView(in:)) as? EditorTextView
                )
                let gutter = try #require(textView.enclosingScrollView?.verticalRulerView as? LineNumberGutterView)
                window.makeFirstResponder(textView)
                _ = textView.folding?.regions(language: .swift, tabWidth: Layout.editorDefaultTabWidth) // Found now.
                arrange(textView, buffer)
                gutter.isHovered = hovered
                try await SnapshotRenderer.render(
                    window, name: "\(name)-\(code.name)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    /// `layout()` folded with the caret on its header (Fold), `render(into:)` and the struct open; markers of the
    /// open regions shown (pointer over the gutter).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func oneRegionFoldedOthersOpen() async throws {
        try await render("e44d-folded", hovered: true) { textView, buffer in
            let header = (Self.sample as NSString).range(of: "func layout")
            textView.setSelectedRange(NSRange(location: header.location, length: 0))
            #expect(buffer.performFold(.fold))
        }
    }

    /// Fold All with the caret at the top: only the struct's header and the last line stay (folded markers only).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func foldAll() async throws {
        try await render("e44d-foldall", hovered: false) { textView, buffer in
            textView.setSelectedRange(NSRange(location: 0, length: 0))
            #expect(buffer.performFold(.foldAll))
        }
    }
}
