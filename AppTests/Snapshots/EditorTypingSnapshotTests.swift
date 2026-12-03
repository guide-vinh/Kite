import AppKit
import CoreKit
import EditorKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `e44a-*`) for step 44's editing aids: the bracket pair at the
/// caret boxed, Show Whitespace (spaces and tabs), soft wrap at the minimum window, and Settings > Editor. Light and
/// dark; the editor at the default code size and a large one (the UI text size does not scale the editor), the
/// Settings tab at Medium and Extra Large in English and Vietnamese. Fakes only, fixed sample text.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorTypingSnapshotTests {
    private static let editorSize = NSSize(width: 560, height: 220)
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]
    private static let codeSizes: [(name: String, size: Double)] = [
        ("default", Layout.editorDefaultFontSize), ("large", 18),
    ]

    private static let bracketSample = """
    func total(of items: [Item]) -> Int {
        items.reduce(0) { sum, item in
            sum + (item.count * item.price)
        }
    }
    """

    /// Indentation with spaces on two lines and tabs on two, a space run inside a line and trailing spaces.
    private static let whitespaceSample = "struct Point {\n    let x: Int\n\tlet y: Int\n\t\tlet label = \"a  b\"   \n}\n"

    /// A standalone editor showing `text` with `configure` applied, the caret at `caret`.
    private func renderEditor(
        _ name: String,
        text: String,
        caret: Int,
        configure: (inout EditorConfiguration) -> Void
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for code in Self.codeSizes {
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let drawing = try #require(NSAppearance(named: appearance))
                var configuration = EditorConfiguration(
                    fontSize: code.size,
                    tabWidth: Layout.editorDefaultTabWidth,
                    language: .swift,
                    palette: EditorPaletteMapping.palette(theme: .kiteSky, appearance: drawing),
                    autoClosesBrackets: true
                )
                configure(&configuration)
                let buffer = EditorBuffer(text: text)
                let view = CodeEditorView(buffer: buffer, configuration: configuration)
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.editorSize)
                window.displayIfNeeded()
                let textView = try #require(window.contentView.flatMap(HostedEditor.firstTextView(in:)))
                window.makeFirstResponder(textView)
                textView.setSelectedRange(NSRange(location: caret, length: 0))
                try await SnapshotRenderer.render(
                    window, name: "\(name)-\(code.name)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func bracketPairAtTheCaret() async throws {
        // The caret right after `(item.count * item.price)`'s closing parenthesis on line 3.
        let caret = (Self.bracketSample as NSString).range(of: "price)").upperBound
        try await renderEditor("e44a-brackets", text: Self.bracketSample, caret: caret) { _ in }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func whitespaceShown() async throws {
        try await renderEditor("e44a-whitespace", text: Self.whitespaceSample, caret: 0) { configuration in
            configuration.showsWhitespace = true
        }
    }

    /// The workspace at the minimum window with a file of long lines, soft wrap turned on for its tab.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func softWrapAtTheMinimumWindow() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let size = NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: SnapshotSessions.threeTabs()
            )
            let workspace = try #require(await project.open())
            let content = ProjectWindowContent(viewModel: workspace).environment(\.locale, Locale(identifier: "en"))
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
            project.fixture.textFiles.setText(
                EditorTypingSnapshotSample.longLines, at: SnapshotProject.selectedFile,
                fingerprint: FakeTextFileService.fingerprint(1)
            )
            await workspace.select(SnapshotProject.selectedFile).value
            workspace.editorTabs.toggleSoftWrapOfActiveTab()
            #expect(workspace.editorTabs.activeTabWrapsLines)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try await SnapshotRenderer.render(
                window,
                name: "e44a-softwrap-min",
                appearance: appearanceName,
                in: directory
            )
            await project.close()
            window.close()
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: EditorTypingSnapshotTests.self)
            .pairs(EditorTypingSnapshotTests.sizes, EditorTypingSnapshotTests.languages)
    )
    func editorSettingsTab(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for (appearanceName, appearance) in matrix.appearances() {
            let store = FakeSettingsStore()
            let settings = TextSizeSnapshotTests.theme(size, store: store)
            let view = SettingsView(
                general: GeneralSettingsViewModel(store: store),
                terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                keymap: KeymapSettingsViewModel(store: store),
                navigation: SettingsNavigationViewModel(selectedTab: .editor)
            )
            .appTheme(settings)
            .environment(TerminalEngineSettingsViewModel(store: store))
            .environment(\.locale, Locale(identifier: language))
            let scale = size.scale
            let contentSize = NSSize(
                width: scale.length(Layout.settingsWindowWidth),
                height: Layout.contentFrameHeight(windowHeight: Layout.settingsWindowHeight(at: scale))
            )
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: contentSize)
            let name = "e44a-settings-editor-\(size.rawValue)-\(language)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            window.close()
        }
    }
}
