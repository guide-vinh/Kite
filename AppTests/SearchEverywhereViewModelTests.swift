import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Search Everywhere's view model over a scripted index and a fake menu: tabs (Tab / ⇧Tab, `>`), Files through Quick
/// Open's model, `name:N`, running actions (not disabled ones), Settings rows and Esc.
@MainActor
struct SearchEverywhereViewModelTests {
    private static let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private static let entries = [
        MenuActionEntry(path: ["Edit", "Find…"], shortcutText: "⌘F", isEnabled: true),
        MenuActionEntry(path: ["File", "Save"], shortcutText: "⌘S", isEnabled: true),
        MenuActionEntry(path: ["View", "Bigger"], shortcutText: "⌃⇧=", isEnabled: false),
    ]

    @MainActor
    private struct Harness {
        let index = FakeFileIndex()
        let menu = FakeMenuActionProvider(entries: SearchEverywhereViewModelTests.entries)
        let navigation = SettingsNavigationViewModel()
        let viewModel: SearchEverywhereViewModel
        let events = CallRecorder<String>()

        init() async throws {
            let controller = ProjectIndexController(
                root: SearchEverywhereViewModelTests.root, errors: WorkspaceErrorReporter(),
                logger: WorkspaceFixture.logger
            )
            controller.install(index)
            await controller.rebuild(options: FileIndexOptions()).value
            let files = QuickOpenViewModel(projectRoot: SearchEverywhereViewModelTests.root, index: controller)
            let context = SearchEverywhereContext(actions: menu, settingsNavigation: navigation)
            viewModel = try SearchEverywhereViewModel(
                files: files, context: context, bundle: LocalizationBundle.bundle(for: "en"),
                locale: Locale(identifier: "en")
            )
            let events = events
            files.onOpenFile = { events.record("open \($0.lastPathComponent)") }
            viewModel.onOpenFileAtLine = { events.record("open \($0.lastPathComponent) at \($1.line):\($1.column)") }
            viewModel.restoreFocus = { events.record("restore focus") }
            viewModel.openSettingsWindow = { events.record("settings window") }
        }

        func type(_ query: String) async {
            viewModel.query = query
            await viewModel.files.searchTask?.value
        }
    }

    private static func match(_ path: String, offsets: [Int]) -> FuzzyMatch {
        FuzzyMatch(entry: IndexedEntry(relativePath: path, isDirectory: false), score: 1, matchedOffsets: offsets)
    }

    private static func titles(_ items: [SearchEverywhereItem]) -> [String] {
        items.map { item in
            switch item {
            case let .file(row): row.relativePath
            case let .action(entry, _): entry.title
            case let .setting(_, title, _, _): title
            case let .findInFiles(query): "Find in Files: " + query
            }
        }
    }

    @Test func presentReadsTheMenuOnceAndShowsTheTab() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.actions)
        #expect(harness.viewModel.isPresented)
        #expect(harness.viewModel.files.isPresented, "the Files tab's model is live while the card is shown")
        #expect(harness.viewModel.tab == .actions)
        #expect(harness.menu.snapshotCount == 1)
        #expect(Self.titles(harness.viewModel.items) == ["Find…", "Save", "Bigger"])
        harness.viewModel.dismiss()
        harness.viewModel.present(.files)
        #expect(harness.menu.snapshotCount == 2, "read again at each opening")
    }

    /// The folder-click setting: its keywords name Finder, so "find" finds it too.
    static let folderClick = "Open folder paths with a single click"

    /// AUDIT3 SE9: double-⇧ (or Go to File) while the card is open keeps the typed query and only moves the tab.
    @Test func presentingAgainWhileOpenKeepsTheQuery() async throws {
        let harness = try await Harness()
        await harness.index.setResults([Self.match("src/Find.swift", offsets: [4, 5, 6, 7])], for: "find")
        harness.viewModel.present(.files)
        await harness.type("find")
        harness.viewModel.present(.all)
        await harness.viewModel.files.searchTask?.value
        #expect(harness.viewModel.isPresented)
        #expect(harness.viewModel.tab == .all)
        #expect(harness.viewModel.query == "find")
        #expect(harness.viewModel.files.query == "find")
        #expect(Self.titles(harness.viewModel.sectionItems) == ["src/Find.swift", "Find…", Self.folderClick])
        harness.viewModel.present(.all)
        #expect(harness.viewModel.query == "find", "the same tab again changes nothing")
        #expect(harness.events.values.isEmpty, "the card never closed, so the focus was never handed back")
    }

    @Test func tabAndShiftTabSwitchTabsAndWrap() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.all)
        let coordinator = QuickOpenField.Coordinator(viewModel: harness.viewModel)
        let (field, textView) = (NSTextField(), NSTextView())
        #expect(coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.insertTab(_:))))
        #expect(harness.viewModel.tab == .files)
        #expect(harness.viewModel.switchTab(by: 1))
        #expect(harness.viewModel.switchTab(by: 1))
        #expect(harness.viewModel.tab == .settings)
        #expect(harness.viewModel.switchTab(by: 1))
        #expect(harness.viewModel.tab == .all, "wraps after the last tab")
        #expect(coordinator.control(field, textView: textView, doCommandBy: #selector(NSResponder.insertBacktab(_:))))
        #expect(harness.viewModel.tab == .settings, "⇧Tab wraps before the first tab")
        let goToLine = QuickOpenField.Coordinator(viewModel: GoToLineViewModel())
        #expect(
            !goToLine.control(field, textView: textView, doCommandBy: #selector(NSResponder.insertTab(_:))),
            "a card without tabs leaves Tab to AppKit"
        )
    }

    @Test func aLeadingGreaterThanSwitchesToActionsAndIsConsumed() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.files)
        await harness.type(">sa")
        #expect(harness.viewModel.tab == .actions)
        #expect(harness.viewModel.query == "sa")
        #expect(harness.viewModel.files.query.isEmpty, "Actions does not search files")
        #expect(Self.titles(harness.viewModel.items) == ["Save"])
    }

    @Test func filesAndAllSearchTheIndexAndGroupByKind() async throws {
        let harness = try await Harness()
        await harness.index.setResults([Self.match("src/Find.swift", offsets: [4, 5, 6, 7])], for: "find")
        harness.viewModel.present(.files)
        await harness.type("find")
        #expect(harness.viewModel.files.query == "find")
        #expect(Self.titles(harness.viewModel.items) == ["src/Find.swift"])
        harness.viewModel.select(.all)
        await harness.viewModel.files.searchTask?.value
        #expect(harness.viewModel.sections.map(\.kind) == [.files, .actions, .settings])
        #expect(Self.titles(harness.viewModel.sectionItems) == ["src/Find.swift", "Find…", Self.folderClick])
        // All ends with the hand-off to Find in Files (step 25 round C2b).
        #expect(
            Self.titles(harness.viewModel.items) == ["src/Find.swift", "Find…", Self.folderClick, "Find in Files: find"]
        )
        harness.viewModel.moveSelection(by: 5)
        #expect(harness.viewModel.selectedIndex == 3, "clamped to the last row")
        harness.viewModel.select(.settings)
        #expect(harness.viewModel.files.query.isEmpty)
        #expect(harness.viewModel.selectedIndex == 0)
    }

    @Test func nameColonLineOpensTheFileAtThatLine() async throws {
        let harness = try await Harness()
        await harness.index.setResults([Self.match("main.swift", offsets: [0, 1, 2, 3])], for: "main")
        harness.viewModel.present(.files)
        await harness.type("main:12:3")
        #expect(harness.viewModel.files.query == "main")
        harness.viewModel.confirm()
        #expect(harness.events.values == ["restore focus", "open main.swift at 12:3"])
        #expect(!harness.viewModel.isPresented)
        #expect(!harness.viewModel.files.isPresented)
    }

    @Test func aFileWithoutALineOpensLikeQuickOpen() async throws {
        let harness = try await Harness()
        await harness.index.setResults([Self.match("main.swift", offsets: [0])], for: "m")
        harness.viewModel.present(.all)
        await harness.type("m")
        harness.viewModel.confirm()
        #expect(harness.events.values == ["restore focus", "open main.swift"])
    }

    @Test func runningAnActionClosesFirstThenRunsAndRemembersIt() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.actions)
        await harness.type("save")
        harness.viewModel.confirm()
        #expect(!harness.viewModel.isPresented)
        #expect(harness.events.values == ["restore focus"])
        #expect(harness.menu.performed.isEmpty, "the item runs after the focus is back")
        await harness.viewModel.runTask?.value
        #expect(harness.menu.performed == [["File", "Save"]])
        #expect(harness.viewModel.context.recentActions == [["File", "Save"]])
        harness.viewModel.present(.all)
        #expect(Self.titles(harness.viewModel.items) == ["Save"], "All, empty: only the recent actions")
        harness.viewModel.present(.actions)
        #expect(Self.titles(harness.viewModel.items) == ["Save", "Find…", "Bigger"], "recent first")
    }

    @Test func aDisabledActionDoesNotRun() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.actions)
        await harness.type("bigger")
        harness.viewModel.confirm()
        await harness.viewModel.runTask?.value
        #expect(harness.viewModel.isPresented, "the card stays open")
        #expect(harness.menu.performed.isEmpty)
        #expect(harness.viewModel.context.recentActions.isEmpty)
    }

    @Test func aSettingsRowOpensSettingsOnTheControl() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.settings)
        #expect(harness.viewModel.items.count == SettingsControl.allCases.count)
        await harness.type("theme")
        #expect(Self.titles(harness.viewModel.items).first == "Theme")
        harness.viewModel.confirm()
        #expect(harness.events.values == ["restore focus", "settings window"])
        #expect(harness.navigation.selectedTab == .appearance)
        #expect(harness.navigation.takeFocusRequest(for: .theme))
        #expect(!harness.navigation.takeFocusRequest(for: .theme), "taken once")
    }

    /// All's last row hands the field's text to Find in Files (step 25 round C2b): only in All, only for a query that
    /// is not blank; Return on it closes the card (keyboard given back first), then opens the popup with the text.
    @Test func findInFilesRowIsAllsLastRowAndRunsTheHandOff() async throws {
        let harness = try await Harness()
        harness.viewModel.onFindInFiles = { harness.events.record("find in files \($0)") }
        harness.viewModel.present(.all)
        await harness.type("   ")
        #expect(harness.viewModel.textSearchItem == nil)
        await harness.type("sa")
        #expect(Self.titles(harness.viewModel.sectionItems).first == "Save")
        #expect(harness.viewModel.items == harness.viewModel.sectionItems + [.findInFiles(query: "sa")])
        harness.viewModel.select(.actions)
        #expect(harness.viewModel.textSearchItem == nil, "not in Actions")
        #expect(Self.titles(harness.viewModel.items) == ["Save"])
        harness.viewModel.select(.all)
        harness.viewModel.moveSelection(by: harness.viewModel.items.count)
        #expect(harness.viewModel.selectedItem == .findInFiles(query: "sa"))
        harness.viewModel.confirm()
        await harness.viewModel.confirmTask?.value // Back on All, the files search runs again first (AUDIT3 SE12).
        #expect(!harness.viewModel.isPresented)
        #expect(harness.events.values == ["restore focus", "find in files sa"])
    }

    /// AUDIT3 SE11: a `name:N` query hands only `name` to Find in Files, as the file rows search for it.
    @Test func findInFilesRowDropsTheLineSuffix() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.all)
        await harness.type("foo:12")
        #expect(harness.viewModel.textSearchItem == .findInFiles(query: "foo"))
        await harness.type("a:b")
        #expect(harness.viewModel.textSearchItem == .findInFiles(query: "a:b"), "no line: the text as typed")
    }

    /// AUDIT3 SE12: Return while the files search of the typed text runs waits for it and opens its top row, not the
    /// row of the text typed before.
    @Test func returnDuringAFilesSearchOpensItsResultNotTheStaleRow() async throws {
        let harness = try await Harness()
        await harness.index.setResults([Self.match("main.swift", offsets: [0])], for: "m")
        await harness.index.setResults([Self.match("model.swift", offsets: [0, 1])], for: "mo")
        harness.viewModel.present(.all)
        await harness.type("m")
        await harness.index.hold("mo")
        harness.viewModel.query = "mo"
        #expect(Self.titles(harness.viewModel.sectionItems).first == "main.swift", "the older text's row still shows")
        harness.viewModel.confirm()
        #expect(harness.events.values.isEmpty, "nothing runs while the search runs")
        await harness.index.release("mo")
        await harness.viewModel.confirmTask?.value
        #expect(harness.events.values == ["restore focus", "open model.swift"])
    }

    @Test func escapeClosesAndRestoresTheFocusOnce() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.all)
        harness.viewModel.dismiss()
        harness.viewModel.dismiss()
        #expect(!harness.viewModel.isPresented)
        #expect(!harness.viewModel.files.isPresented)
        #expect(harness.events.values == ["restore focus"])
    }

    @Test func statusLineReadsHintNoMatchesAndIndexing() async throws {
        let harness = try await Harness()
        harness.viewModel.present(.all)
        #expect(harness.viewModel.statusText == String(localized: "searchEverywhere.hint", table: "Search"))
        #expect(harness.viewModel.textSearchItem == nil, "no Find in Files row for an empty query")
        await harness.type("zzz")
        #expect(harness.viewModel.statusText == String(localized: "quickOpen.noMatches", table: "Search"))
        #expect(harness.viewModel.items == [.findInFiles(query: "zzz")], "the Find in Files row under No matches")
        harness.viewModel.select(.actions)
        await harness.type("save")
        #expect(harness.viewModel.statusText == nil)
    }
}
