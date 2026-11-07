import AppKit
@testable import Kite
import Testing

/// Brief 33, the rest of the defect: the other ways a terminal takes the keyboard yield to an open card too, through
/// the real view models in the real window (fakes only).
/// - ⌘T and Open Terminal Here (`TerminalTabsViewModel.newTab`) are user actions, like a tool window key: they close
///   the card first, then the new tab takes the keyboard; while git runs they do nothing.
/// - A terminal tab that becomes visible on its own (the selected tab closed, the first tab of a new window) does not
///   take the keyboard from an open card.
@MainActor
@Suite(.serialized)
struct TerminalTabOverCardTests {
    /// When the first responder is checked again after it moved: the focus must not move back.
    private static let samples: [Duration] = [.milliseconds(50), .milliseconds(150), .milliseconds(300),
                                              .milliseconds(500), .milliseconds(1000)]

    private func make() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true,
            sessions: (0 ..< 3).map { _ in FakeTerminalSession(view: FocusableView()) },
            gitStatus: SnapshotChanges.status(root: SnapshotProject.root)
        )
        #expect(await Poll.until {
            harness.editorFrame() != nil && !harness.workspace.terminal.tabs.isEmpty
                && harness.workspace.editorTabs.activeEditor?.document?.buffer != nil
        })
        return harness
    }

    private var fieldHasKeyboard: @MainActor (ToolWindowsWindow) -> Bool {
        { ($0.window.firstResponder as? NSTextView)?.isFieldEditor == true }
    }

    /// Opens Find in Files or Search Everywhere from the editor and waits until its field holds the keyboard.
    private func openCard(searchEverywhere: Bool, in harness: ToolWindowsWindow) async throws {
        let editor = try #require(harness.window.contentView.flatMap(HostedEditor.firstTextView(in:)))
        #expect(harness.window.makeFirstResponder(editor))
        if searchEverywhere {
            harness.workspace.showSearchEverywhere(.all)
        } else {
            harness.workspace.showFindInFiles()
        }
        let hasKeyboard = await Poll.until { fieldHasKeyboard(harness) }
        #expect(hasKeyboard, "the card's field holds the keyboard")
    }

    private func isCardUp(_ harness: ToolWindowsWindow) -> Bool {
        harness.workspace.findPopup.isPresented || harness.workspace.searchEverywhere.isPresented
    }

    /// `holds` stays true at every sample after it first turned true.
    private func keeps(_ holds: @MainActor () -> Bool) async throws -> Bool {
        guard await Poll.until(holds) else {
            return false
        }
        var elapsed: Duration = .zero
        for sample in Self.samples {
            try await Task.sleep(for: sample - elapsed)
            elapsed = sample
            guard holds() else {
                return false
            }
        }
        return true
    }

    /// ⌘T (Terminal > New Terminal Tab calls `newTab()`) over Find in Files and over Search Everywhere.
    @Test(arguments: [false, true])
    func newTerminalTabClosesTheCardThenTakesTheKeyboard(searchEverywhere: Bool) async throws {
        let harness = try await make()
        let terminal = harness.workspace.terminal
        try await openCard(searchEverywhere: searchEverywhere, in: harness)
        let tabCount = terminal.tabs.count

        terminal.newTab()

        #expect(!isCardUp(harness), "the card closes before the new tab takes the keyboard")
        #expect(terminal.tabs.count == tabCount + 1)
        let newView = try #require(terminal.selectedTab?.hostedView)
        #expect(try await keeps { harness.window.firstResponder === newView }, "the new tab keeps the keyboard")
        await harness.close()
    }

    /// The selected tab closed under a card: the tab shown in its place does not take the card's keyboard.
    @Test func aTabShownOnItsOwnLeavesTheCardTheKeyboard() async throws {
        let harness = try await make()
        let terminal = harness.workspace.terminal
        harness.workspace.toggleToolWindow(.terminal) // Focus the terminal, then open a second tab.
        terminal.newTab()
        #expect(terminal.tabs.count == 2)
        #expect(await Poll.until { harness.window.firstResponder === terminal.selectedTab?.hostedView })
        try await openCard(searchEverywhere: false, in: harness)

        terminal.closeSelectedTab()

        #expect(harness.workspace.findPopup.isPresented)
        #expect(try await keeps { fieldHasKeyboard(harness) }, "the card's field keeps the keyboard")
        await harness.close()
    }
}
