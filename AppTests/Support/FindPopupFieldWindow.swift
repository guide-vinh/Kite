import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Find in Files popup alone in a key window at a UI text size, over a fake search with results, with the globs
/// shown: the three AppKit fields as the card lays them out.
@MainActor
struct FindPopupFieldWindow {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let windowSize = NSSize(width: 1000, height: 700)

    let searcher: FakeContentSearcher
    let find: FindInFilesViewModel
    let popup: FindInFilesPopupViewModel
    let window: NSWindow

    static func make(
        scale: UIScale = .medium,
        query: String = "foo",
        size: NSSize = windowSize,
        locale: Locale = Locale(identifier: "en")
    ) async throws -> FindPopupFieldWindow {
        let searcher = FakeContentSearcher()
        await searcher.setOutcome(.success(ContentSearchResult(
            matches: [ContentSearchMatch(
                relativePath: "a.swift", line: 2, column: 1, lineText: "foo", matchRanges: [0 ..< 3]
            )],
            isTruncated: false
        )))
        let find = FindInFilesViewModel(
            projectRoot: root, errors: WorkspaceErrorReporter(), logger: WorkspaceFixture.logger
        )
        find.searcher = { searcher }
        find.query = query
        find.showsFilters = true
        find.includeText = "*.swift"
        find.excludeText = "*Tests.swift"
        await find.searchNow().value
        let preview = FindPreviewViewModel(
            projectRoot: root, service: FakeTextFileService(), logger: WorkspaceFixture.logger
        )
        let popup = FindInFilesPopupViewModel(find: find, preview: preview)
        popup.present()
        let view = FindInFilesPopup(
            popup: popup, icons: FileIconStore(provider: FakeFileIconProvider()),
            style: FindPreviewTextStyle(fontName: nil, fontSize: Layout.terminalDefaultFontSize, tabWidth: 4)
        )
        let window = HostingWindowFactory.makeWindow(
            with: view.environment(\.palette, Palette(theme: .kiteSky)).environment(\.uiScale, scale)
                .environment(\.locale, locale),
            size: size, appearsKey: true
        )
        window.makeKeyAndOrderFront(nil)
        let hosted = FindPopupFieldWindow(searcher: searcher, find: find, popup: popup, window: window)
        #expect(await Poll.until { hosted.editor != nil }, "the query field takes the keyboard")
        return hosted
    }

    /// The three fields, in the order of the card: the query, the include glob, the exclude glob.
    var fields: [FindPopupNativeField] {
        window.contentView.map(Self.fields(under:)) ?? []
    }

    /// The field editor that has the keyboard.
    var editor: NSTextView? {
        guard let editor = window.firstResponder as? NSTextView, editor.isFieldEditor else {
            return nil
        }
        return editor
    }

    /// The field that has the keyboard.
    var focusedField: FindPopupNativeField? {
        fields.first { $0.currentEditor() != nil && $0.currentEditor() === editor }
    }

    private static func fields(under view: NSView) -> [FindPopupNativeField] {
        (view as? FindPopupNativeField).map { [$0] } ?? view.subviews.flatMap(fields(under:))
    }
}
