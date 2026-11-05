import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Find in Files popup in a workspace (step 25 round C2b): the query, options and globs stay across openings of
/// the same window; Esc / a click outside gives the keyboard back once; the popup and the other cards close each
/// other; Search Everywhere's "Find in Files: <query>" row hands its text to the popup; the preview reads through the
/// workspace's text file service with the editor's font and tab width.
@MainActor
struct FindInFilesPopupWorkspaceTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)

    @Test func queryOptionsAndGlobsPersistAcrossOpeningsOfTheSameWindow() {
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        let restored = CallRecorder<Bool>()
        workspace.findPopup.restoreFocus = { restored.record(true) }
        workspace.showFindInFiles()
        let find = workspace.findPopup.find
        find.query = "viewModel"
        find.isCaseSensitive = true
        find.isWholeWord = true
        find.isRegex = true
        find.showsFilters = true
        find.includeText = "*.swift"
        find.excludeText = "*Tests.swift"
        workspace.findPopup.dismiss()
        workspace.findPopup.dismiss() // Already closed: the keyboard is given back once.
        #expect(!workspace.findPopup.isPresented)
        #expect(restored.count == 1)

        workspace.showFindInFiles()
        #expect(workspace.findPopup.isPresented)
        #expect(find.query == "viewModel")
        #expect(find.isCaseSensitive && find.isWholeWord && find.isRegex && find.showsFilters)
        #expect(find.includeText == "*.swift")
        #expect(find.excludeText == "*Tests.swift")

        workspace.showFindInFiles(query: "  ") // A blank text keeps the last query.
        #expect(find.query == "viewModel")
        workspace.showFindInFiles(query: "other")
        #expect(find.query == "other")
        #expect(find.isCaseSensitive && find.includeText == "*.swift", "a new text keeps the options and globs")
    }

    @Test func thePopupAndTheOtherCardsCloseEachOther() {
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        workspace.showFindInFiles()
        workspace.showSearchEverywhere(.all)
        #expect(!workspace.findPopup.isPresented)
        #expect(workspace.searchEverywhere.isPresented)

        workspace.showFindInFiles()
        #expect(workspace.findPopup.isPresented)
        #expect(!workspace.searchEverywhere.isPresented)
        #expect(!workspace.quickOpen.isPresented)

        workspace.showRecentFiles()
        #expect(!workspace.findPopup.isPresented)
        #expect(workspace.quickOpen.isPresented)
        workspace.showFindInFiles()
        #expect(!workspace.quickOpen.isPresented)
    }

    @Test func searchEverywheresFindInFilesRowOpensThePopupWithTheQuery() async {
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        let events = CallRecorder<String>()
        workspace.searchEverywhere.restoreFocus = { events.record("search everywhere gives the keyboard back") }
        workspace.showSearchEverywhere(.all)
        workspace.searchEverywhere.query = "needle"
        await workspace.quickOpen.searchTask?.value
        #expect(workspace.searchEverywhere.items.last == .findInFiles(query: "needle"))
        workspace.searchEverywhere.moveSelection(by: workspace.searchEverywhere.items.count)
        #expect(workspace.searchEverywhere.selectedItem == .findInFiles(query: "needle"), "↓ reaches the row")
        workspace.searchEverywhere.confirm() // Return.
        #expect(!workspace.searchEverywhere.isPresented)
        #expect(events.values == ["search everywhere gives the keyboard back"])
        #expect(workspace.findPopup.isPresented)
        #expect(workspace.findInFiles.query == "needle")
    }

    @Test func thePreviewReadsThroughTheWorkspaceServicesWithTheEditorsStyle() async {
        let fixture = WorkspaceFixture()
        fixture.store.set(2, for: AppSettings.editorTabWidth)
        let file = root.appending(path: "a.swift", directoryHint: .notDirectory)
        fixture.textFiles.setText(
            "let a = 1\nlet needle = 2\n",
            at: file,
            fingerprint: FakeTextFileService.fingerprint(1)
        )
        let workspace = fixture.makeWorkspace(project: root)
        #expect(workspace.findPopup.preview.projectRoot == root)
        #expect(workspace.findPreviewStyle.tabWidth == 2)
        #expect(workspace.findPreviewStyle.fontSize == workspace.terminal.appearance.editorFontSize)
        #expect(workspace.findPreviewStyle.fontName == workspace.terminal.appearance.terminalFontName)

        let match = ContentSearchMatch(
            relativePath: "a.swift", line: 2, column: 5, lineText: "let needle = 2", matchRanges: [4 ..< 10]
        )
        await workspace.findPopup.preview.show(match).value
        guard case let .excerpt(excerpt) = workspace.findPopup.preview.state else {
            Issue.record("no excerpt: \(workspace.findPopup.preview.state)")
            return
        }
        #expect(excerpt.relativePath == "a.swift")
        #expect(excerpt.matchLine == 2)
    }
}
