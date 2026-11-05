import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Find in Files popup's keys in its query field, fed as real key-down events (`RealKeyEvent`, never posted)
/// through the hosting window: ↑/↓ move over the result lines, Return opens the selected line and closes, ⌘↩ and ⇧↩
/// open it and keep the popup open, Esc closes it.
@MainActor
struct FindInFilesPopupKeyTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)

    private static func match(_ path: String, _ line: Int) -> ContentSearchMatch {
        ContentSearchMatch(relativePath: path, line: line, column: 1, lineText: "foo", matchRanges: [0 ..< 3])
    }

    @MainActor
    private struct Harness {
        let viewModel: FindInFilesViewModel
        let popup: FindInFilesPopupViewModel
        let window: NSWindow
        let opened: CallRecorder<String>
        let dismissals: CallRecorder<Bool>

        func press(_ key: Character, _ modifiers: Set<ShortcutModifier> = []) throws {
            try window.sendEvent(RealKeyEvent.keyDown(for: Shortcut(key: key, modifiers: modifiers)))
        }
    }

    private func makeHarness() async throws -> Harness {
        let searcher = FakeContentSearcher()
        await searcher.setOutcome(.success(ContentSearchResult(
            matches: [Self.match("a.swift", 2), Self.match("b.swift", 5), Self.match("b.swift", 8)], isTruncated: false
        )))
        let viewModel = FindInFilesViewModel(
            projectRoot: Self.root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        viewModel.searcher = { searcher }
        let opened = CallRecorder<String>()
        viewModel.onOpen = { url, line, _, _ in opened.record("\(url.lastPathComponent):\(line)") }
        viewModel.query = "foo"
        await viewModel.searchNow().value
        let preview = FindPreviewViewModel(
            projectRoot: Self.root, service: FakeTextFileService(), logger: WorkspaceFixture.logger
        )
        let popupModel = FindInFilesPopupViewModel(find: viewModel, preview: preview)
        popupModel.present()
        let popup = FindInFilesPopup(
            popup: popupModel, icons: FileIconStore(provider: FakeFileIconProvider()),
            style: FindPreviewTextStyle(fontName: nil, fontSize: Layout.terminalDefaultFontSize, tabWidth: 4)
        )
        let window = HostingWindowFactory.makeWindow(
            with: popup.environment(\.palette, Palette(theme: .kiteSky)), size: NSSize(width: 1000, height: 700),
            appearsKey: true
        )
        window.makeKeyAndOrderFront(nil)
        #expect(await Poll.until { window.firstResponder is NSTextView }, "the query field takes the keyboard")
        let dismissals = CallRecorder<Bool>()
        let restore = popupModel.restoreFocus
        popupModel.restoreFocus = {
            dismissals.record(true)
            restore?()
        }
        return Harness(viewModel: viewModel, popup: popupModel, window: window, opened: opened, dismissals: dismissals)
    }

    @Test func arrowsMoveOverResultLinesAndReturnOpensAndCloses() async throws {
        let harness = try await makeHarness()
        defer { harness.window.close() }
        #expect(harness.viewModel.selectedLine == FindLineID(path: "a.swift", line: 2))
        try harness.press(KeyEquivalent.downArrow.character)
        try harness.press(KeyEquivalent.downArrow.character)
        #expect(harness.viewModel.selectedLine == FindLineID(path: "b.swift", line: 8))
        try harness.press(KeyEquivalent.upArrow.character)
        #expect(harness.viewModel.selectedLine == FindLineID(path: "b.swift", line: 5))
        #expect(harness.viewModel.query == "foo", "the arrows do not edit the query")
        try harness.press(KeyEquivalent.return.character)
        #expect(harness.opened.values == ["b.swift:5"])
        #expect(harness.dismissals.count == 1)
        #expect(!harness.popup.isPresented)
    }

    @Test func commandOrShiftReturnOpensAndKeepsThePopupOpen() async throws {
        let harness = try await makeHarness()
        defer { harness.window.close() }
        try harness.press(KeyEquivalent.return.character, [.command])
        try harness.press(KeyEquivalent.downArrow.character)
        try harness.press(KeyEquivalent.return.character, [.shift])
        #expect(harness.opened.values == ["a.swift:2", "b.swift:5"])
        #expect(harness.dismissals.count == 0)
        #expect(harness.popup.isPresented)
    }

    /// Esc in the query field closes the popup (once) without opening anything (step 25 round C2b).
    @Test func escapeClosesThePopup() async throws {
        let harness = try await makeHarness()
        defer { harness.window.close() }
        try harness.press(KeyEquivalent.escape.character)
        #expect(!harness.popup.isPresented)
        #expect(harness.dismissals.count == 1)
        #expect(harness.opened.values.isEmpty)
    }
}
