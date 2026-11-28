import LiveCheckCore
import Testing

/// ROWL: ⇧⌘G waits until the open panel's file browser takes keys and is sent again when no Go to field shows.
struct OpenPanelGoToTests {
    let policy = OpenPanelGoToPolicy(readyLimit: .seconds(5), fieldWait: .seconds(3), maxSends: 3)
    /// LC7's readout before ⇧⌘G could land: the panel's shell is up (its Open button found) but the remote browser
    /// has no focus yet.
    let shellOnly = OpenPanelFocus(panelIsFocusedWindow: true, focusedRole: "AXWindow", focusIsInPanel: true)
    let notFocusedWindow = OpenPanelFocus(panelIsFocusedWindow: false, focusedRole: "AXList", focusIsInPanel: false)
    /// LC7's readout 5 s later: the browser's list has the focus.
    let browser = OpenPanelFocus(panelIsFocusedWindow: true, focusedRole: "AXList", focusIsInPanel: true)

    @Test func firstGoToWaitsWhileThePanelDoesNotTakeKeys() {
        #expect(!shellOnly.takesKeys)
        #expect(!notFocusedWindow.takesKeys)
        #expect(policy.decide(focus: shellOnly, sends: 0, sinceStart: .zero, sinceLastSend: nil) == .wait)
        #expect(policy.decide(focus: notFocusedWindow, sends: 0, sinceStart: .seconds(2), sinceLastSend: nil) == .wait)
    }

    @Test func firstGoToGoesOnceTheBrowserHasTheFocus() {
        #expect(browser.takesKeys)
        #expect(policy.decide(focus: browser, sends: 0, sinceStart: .milliseconds(300), sinceLastSend: nil)
            == .send(ready: true))
    }

    @Test func browserRolesTakeKeysOnlyInThePanel() {
        for role in ["AXOutline", "AXBrowser", "AXTable"] {
            #expect(OpenPanelFocus(panelIsFocusedWindow: true, focusedRole: role, focusIsInPanel: true).takesKeys)
        }
        #expect(!OpenPanelFocus(panelIsFocusedWindow: true, focusedRole: "AXList", focusIsInPanel: false).takesKeys)
        #expect(!OpenPanelFocus(panelIsFocusedWindow: true, focusedRole: nil, focusIsInPanel: false).takesKeys)
    }

    @Test func firstGoToIsSentAnywayAfterTheReadyLimit() {
        #expect(policy.decide(focus: shellOnly, sends: 0, sinceStart: .seconds(5), sinceLastSend: nil)
            == .send(ready: false))
    }

    @Test func goToIsSentAgainWhenNoFieldShows() {
        #expect(policy.decide(focus: browser, sends: 1, sinceStart: .seconds(2), sinceLastSend: .seconds(1)) == .wait)
        #expect(policy.decide(focus: browser, sends: 1, sinceStart: .seconds(4), sinceLastSend: .seconds(3))
            == .send(ready: true))
        #expect(policy.decide(focus: shellOnly, sends: 2, sinceStart: .seconds(7), sinceLastSend: .seconds(3))
            == .send(ready: false))
    }

    @Test func givesUpAfterTheLastSend() {
        let decision = policy.decide(focus: browser, sends: 3, sinceStart: .seconds(10), sinceLastSend: .seconds(3))
        guard case let .giveUp(reason) = decision else {
            Issue.record("expected giveUp, got \(decision)")
            return
        }
        #expect(reason.contains("3 × ⇧⌘G"))
    }

    @Test func summaryNamesFocusWithoutFileNames() {
        #expect(browser.summary == "panel focused window: yes; focused: AXList (in the panel)")
        #expect(OpenPanelFocus(panelIsFocusedWindow: false, focusedRole: nil, focusIsInPanel: false).summary
            == "panel focused window: no; focused: nothing (not in the panel)")
    }

    @Test func defaultsComeFromNamedConstants() {
        let defaults = OpenPanelGoToPolicy()
        #expect(defaults.readyLimit == Timing.openPanelReadyWait)
        #expect(defaults.fieldWait == Timing.goToFieldWait)
        #expect(defaults.maxSends == Limits.goToSends)
        #expect(defaults.maxSends > 1)
    }
}
