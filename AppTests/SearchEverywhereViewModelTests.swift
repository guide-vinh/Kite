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
        harness.viewModel.present(.files)
        #expect(harness.menu.snapshotCount == 2, "read again at each opening")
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
        #expect(harness.viewModel.sections.map(\.kind) == [.files, .actions])
        #expect(Self.titles(harness.viewModel.items) == ["src/Find.swift", "Find…"])
        harness.viewModel.moveSelection(by: 5)
        #expect(harness.viewModel.selectedIndex == 1, "clamped to the last row")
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
        await harness.type("zzz")
        #expect(harness.viewModel.statusText == String(localized: "quickOpen.noMatches", table: "Search"))
        harness.viewModel.select(.actions)
        await harness.type("save")
        #expect(harness.viewModel.statusText == nil)
    }
}
