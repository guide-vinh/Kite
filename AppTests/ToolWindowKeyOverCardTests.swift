import AppKit
@testable import Kite
import Testing

/// Brief 33: a tool window's key pressed while a card holds the keyboard (View > Tool Windows, the path of every tool
/// window key) closes the card first, as every other opener does, then focuses the tool window. Before the fix the
/// terminal took the keyboard and the card stayed open, so the user typed into a terminal behind a card. Through the
/// real view models in the real window (fakes only).
@MainActor
@Suite(.serialized)
struct ToolWindowKeyOverCardTests {
    /// A card that holds the keyboard when it opens.
    enum Card: CaseIterable, Sendable {
        case findInFiles, searchEverywhere, goToLine, recentFiles
    }

    /// When the first responder is checked again after it moved: the focus must not come back to a closed card.
    private static let samples: [Duration] = [.milliseconds(50), .milliseconds(150), .milliseconds(300),
                                              .milliseconds(500), .milliseconds(1000)]

    private func make() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: FocusableView())],
            gitStatus: SnapshotChanges.status(root: SnapshotProject.root)
        )
        #expect(await Poll.until {
            harness.editorFrame() != nil && !harness.workspace.terminal.tabs.isEmpty
                && harness.workspace.editorTabs.activeEditor?.document?.buffer != nil
        })
        return harness
    }

    private func open(_ card: Card, in workspace: WorkspaceViewModel) {
        switch card {
        case .findInFiles: workspace.showFindInFiles()
        case .searchEverywhere: workspace.showSearchEverywhere(.all)
        case .goToLine: workspace.showGoToLine()
        case .recentFiles: workspace.showRecentFiles()
        }
    }

    private func isUp(_ card: Card, in workspace: WorkspaceViewModel) -> Bool {
        switch card {
        case .findInFiles: workspace.findPopup.isPresented
        case .searchEverywhere: workspace.searchEverywhere.isPresented
        case .goToLine: workspace.goToLine.isPresented
        case .recentFiles: workspace.quickOpen.isPresented
        }
    }

    /// Opens `card` from the editor and waits until its field holds the keyboard.
    private func openCardWithKeyboard(_ card: Card, in harness: ToolWindowsWindow) async throws {
        let editor = try #require(harness.window.contentView.flatMap(HostedEditor.firstTextView(in:)))
        #expect(harness.window.makeFirstResponder(editor))
        open(card, in: harness.workspace)
        #expect(isUp(card, in: harness.workspace))
        let fieldHasKeyboard = await Poll.until {
            (harness.window.firstResponder as? NSTextView)?.isFieldEditor == true
        }
        #expect(fieldHasKeyboard, "the card's field holds the keyboard")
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

    @Test(arguments: Card.allCases)
    func theTerminalKeyClosesTheCardThenFocusesTheTerminal(card: Card) async throws {
        let harness = try await make()
        let terminalView = try #require(harness.workspace.terminal.selectedTab?.hostedView)
        try await openCardWithKeyboard(card, in: harness)

        harness.workspace.toggleToolWindow(.terminal)

        #expect(!isUp(card, in: harness.workspace), "the card closes before the terminal takes the keyboard")
        #expect(try await keeps { harness.window.firstResponder === terminalView }, "the terminal keeps the keyboard")
        #expect(harness.workspace.toolWindows.focusedToolWindow == .terminal)
        await harness.close()
    }

    /// Every tool window's key goes through the same place: Files too closes the card before taking the keyboard.
    @Test func theFilesKeyClosesTheCardThenFocusesTheTree() async throws {
        let harness = try await make()
        try await openCardWithKeyboard(.findInFiles, in: harness)

        harness.workspace.toggleToolWindow(.files)

        #expect(!harness.workspace.findPopup.isPresented)
        #expect(try await keeps { harness.window.firstResponder is NSTableView }, "the tree keeps the keyboard")
        await harness.close()
    }
}
