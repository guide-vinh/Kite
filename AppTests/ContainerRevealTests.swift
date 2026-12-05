@testable import Kite
import Testing

/// A window layout for `ContainerReveal` (Split layout, nothing maximized, sidebar on Files, panel shown by default).
private func revealLayout(
    _ pane: MaximizedPane? = nil, sidebar: Bool = true, tab: SidebarTab = .files, terminal: Bool = true,
    tabs: Bool = false
) -> ContainerLayout {
    ContainerLayout(
        maximizedPane: pane, isSidebarVisible: sidebar, sidebarTab: tab, isTerminalVisible: terminal,
        showsTerminalsAsTabs: tabs
    )
}

/// ADR 2026-12-05 reveal-the-host-container: which container a mode hides, the steps that bring one back, and where a
/// terminal, Maximize Terminal, the error banner and the terminals' notices go (`ContainerReveal`, pure).
struct ContainerRevealTests {
    @Test(arguments: [
        (revealLayout(), true),
        (revealLayout(.terminal), false),
        (revealLayout(.editor), true),
        (revealLayout(tabs: true), true),
        (revealLayout(.editor, tabs: true), true),
        (revealLayout(sidebar: false, terminal: false), true),
    ])
    func theEditorAreaIsHiddenOnlyByMaximizeTerminal(layout: ContainerLayout, shown: Bool) {
        #expect(ContainerReveal.isShown(.editorArea, in: layout) == shown)
        #expect(ContainerReveal.steps(toShow: .editorArea, in: layout) == (shown ? [] : [.restoreLayout]))
    }

    @Test func aMaximizedEditorAreaKeepsAFileOpenedInItWithoutTheSidebar() {
        // CROSSMODE F12: nothing to restore, so the sidebar stays hidden.
        #expect(ContainerReveal.steps(toShow: .editorArea, in: revealLayout(.editor, sidebar: false, tabs: true)) == [])
    }

    @Test(arguments: [
        (revealLayout(), [ContainerRevealStep]()),
        (revealLayout(terminal: false), [.showTerminalPanel]),
        (revealLayout(.terminal), []),
        (revealLayout(.editor, terminal: false), [.restoreLayout, .showTerminalPanel]),
    ])
    func thePanelComesBackFromClosedOrUnderTheEditorAreasMaximize(
        layout: ContainerLayout, steps: [ContainerRevealStep]
    ) {
        #expect(ContainerReveal.steps(toShow: .terminalPanel, in: layout) == steps)
        #expect(ContainerReveal.isShown(.terminalPanel, in: layout) == steps.isEmpty)
    }

    @Test(arguments: [
        revealLayout(tabs: true),
        revealLayout(.editor, tabs: true),
        revealLayout(terminal: false, tabs: true),
    ])
    func thePanelCannotBeShownInTabsLayout(layout: ContainerLayout) {
        #expect(!ContainerReveal.isShown(.terminalPanel, in: layout))
        #expect(ContainerReveal.steps(toShow: .terminalPanel, in: layout) == nil, "route to the editor area")
    }

    @Test(arguments: [
        (revealLayout(tab: .changes), [ContainerRevealStep]()),
        (revealLayout(tab: .files), [.showSidebar(.changes)]),
        (revealLayout(sidebar: false, tab: .changes), [.showSidebar(.changes)]),
        (revealLayout(.terminal, tab: .changes), [.restoreLayout, .showSidebar(.changes)]),
        (revealLayout(.editor, tab: .changes), [.restoreLayout, .showSidebar(.changes)]),
    ])
    func aSidebarSegmentIsHiddenByAnyMaximizeTheColumnOrAnotherSegment(
        layout: ContainerLayout, steps: [ContainerRevealStep]
    ) {
        #expect(ContainerReveal.steps(toShow: .sidebar(.changes), in: layout) == steps)
    }

    @Test func aTerminalIsHostedWhereItIs() {
        #expect(ContainerReveal.terminalHost(isInEditorArea: true) == .editorArea)
        #expect(ContainerReveal.terminalHost(isInEditorArea: false) == .terminalPanel)
    }

    @Test(arguments: [
        (Bool?.none, revealLayout(), MaximizedPane.terminal),
        (false, revealLayout(), .terminal),
        (true, revealLayout(), .editor),
        (nil, revealLayout(tabs: true), .editor), // CROSSMODE F6: never the hidden panel.
        (true, revealLayout(tabs: true), .editor),
    ])
    func maximizeTerminalMaximizesTheActingTerminalsHost(
        acting: Bool?, layout: ContainerLayout, pane: MaximizedPane
    ) {
        #expect(ContainerReveal.maximizeTarget(actingInEditorArea: acting, layout: layout) == pane)
    }

    @Test(arguments: [
        (revealLayout(), WindowContainer.editorArea),
        (revealLayout(.editor), .editorArea),
        (revealLayout(.terminal), .terminalPanel),
    ])
    func theErrorBannerGoesToTheShownPaneUnderMaximizeTerminal(layout: ContainerLayout, host: WindowContainer) {
        #expect(ContainerReveal.messageHost(in: layout) == host) // CROSSMODE F9
    }

    @Test func theTerminalsNoticesAreOverTheEditorAreaInTabsLayout() {
        #expect(ContainerReveal.terminalNoticesHost(in: revealLayout(tabs: true)) == .editorArea) // F7
        #expect(ContainerReveal.terminalNoticesHost(in: revealLayout()) == .terminalPanel)
    }
}
