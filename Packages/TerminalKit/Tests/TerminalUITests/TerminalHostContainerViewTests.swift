import AppKit
@testable import TerminalUI
import Testing

/// Focus tracking and view reuse of `TerminalHostContainerView`, in an offscreen window (no display needed).
@MainActor
struct TerminalHostContainerViewTests {
    private enum Constants {
        /// Longest wait for the KVO focus report, which hops to the main actor in a new task.
        static let focusTimeout: Duration = .seconds(2)
        static let windowFrame = NSRect(x: 0, y: 0, width: 400, height: 300)
    }

    /// Records every focus report of one container.
    private final class FocusRecorder {
        var reports: [Bool] = []
        var last: Bool? {
            reports.last
        }
    }

    private let window: NSWindow
    private let other = FocusableView()

    init() {
        window = NSWindow(
            contentRect: Constants.windowFrame, styleMask: [.titled], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        let content = NSView(frame: Constants.windowFrame)
        window.contentView = content
        content.addSubview(other)
    }

    private func makeContainer(recorder: FocusRecorder) -> TerminalHostContainerView {
        let container = TerminalHostContainerView(frame: Constants.windowFrame)
        container.onFocusChange = { recorder.reports.append($0) }
        window.contentView?.addSubview(container)
        return container
    }

    private func waitForFocus(_ expected: Bool, of recorder: FocusRecorder) async -> Bool {
        await waitUntil(timeout: Constants.focusTimeout) { recorder.last == expected }
    }

    @Test func reportsFocusOfHostedViewAndItsSubviews() async {
        let recorder = FocusRecorder()
        let container = makeContainer(recorder: recorder)
        let hosted = FocusableView()
        let subview = FocusableView()
        hosted.addSubview(subview)
        #expect(window.makeFirstResponder(other))
        container.update(hostedView: hosted, isSelected: true)
        #expect(window.makeFirstResponder(other))
        #expect(await waitForFocus(false, of: recorder))

        #expect(window.makeFirstResponder(hosted))
        #expect(await waitForFocus(true, of: recorder))

        #expect(window.makeFirstResponder(other))
        #expect(await waitForFocus(false, of: recorder))

        #expect(window.makeFirstResponder(subview))
        #expect(await waitForFocus(true, of: recorder))
        // The first `false` is reported when the empty container enters the window; then one report per change.
        #expect(recorder.reports == [false, true, false, true, false, true])
    }

    @Test func selectingMakesHostedViewFirstResponder() async {
        let recorder = FocusRecorder()
        let container = makeContainer(recorder: recorder)
        let hosted = FocusableView()
        #expect(window.makeFirstResponder(other))
        container.update(hostedView: hosted, isSelected: true)
        #expect(window.firstResponder === hosted)
        #expect(await waitForFocus(true, of: recorder))
    }

    @Test func nonSelectedContainerIsHidden() {
        let container = makeContainer(recorder: FocusRecorder())
        container.update(hostedView: FocusableView(), isSelected: false)
        #expect(container.isHidden)
        container.update(hostedView: container.hostedView, isSelected: true)
        #expect(!container.isHidden)
    }

    @Test func switchingTabsKeepsTheSameHostedViews() async {
        let recorderA = FocusRecorder()
        let recorderB = FocusRecorder()
        let containerA = makeContainer(recorder: recorderA)
        let containerB = makeContainer(recorder: recorderB)
        let viewA = FocusableView()
        let viewB = FocusableView()
        containerA.update(hostedView: viewA, isSelected: true)
        containerB.update(hostedView: viewB, isSelected: false)
        #expect(window.firstResponder === viewA)

        containerA.update(hostedView: viewA, isSelected: false)
        containerB.update(hostedView: viewB, isSelected: true)
        #expect(window.firstResponder === viewB)
        #expect(await waitForFocus(true, of: recorderB))
        #expect(await waitForFocus(false, of: recorderA))

        containerA.update(hostedView: viewA, isSelected: true)
        containerB.update(hostedView: viewB, isSelected: false)
        #expect(containerA.hostedView === viewA)
        #expect(viewA.superview === containerA)
        #expect(containerB.hostedView === viewB)
        #expect(viewB.superview === containerB)
        #expect(window.firstResponder === viewA)
    }

    /// Hiding a focused view makes AppKit walk the key view loop, and the walk asks `acceptsFirstResponder` of the
    /// views
    /// on it: of an `NSHostingView` that reads the view graph running this update, which AttributeGraph logs as a
    /// cycle.
    /// So the container gives the keyboard up first, and nothing is asked.
    @Test func hidingAFocusedTabAsksNoOtherViewForTheKeyboard() async {
        let recorder = FocusRecorder()
        let container = makeContainer(recorder: recorder)
        let neighbour = KeyLoopSpyView(frame: Constants.windowFrame)
        window.contentView?.addSubview(neighbour)
        let hosted = FocusableView()
        container.update(hostedView: hosted, isSelected: true)
        #expect(window.firstResponder === hosted)
        container.nextKeyView = neighbour
        hosted.nextKeyView = neighbour
        neighbour.askedCount = 0

        container.update(hostedView: hosted, isSelected: false)

        #expect(container.isHidden)
        #expect(window.firstResponder === window)
        #expect(neighbour.askedCount == 0)
        #expect(await waitForFocus(false, of: recorder))
    }

    /// A tab that does not hold the keyboard leaves it where it is.
    @Test func hidingAnUnfocusedTabKeepsTheKeyboardWhereItIs() {
        let container = makeContainer(recorder: FocusRecorder())
        let hosted = FocusableView()
        container.update(hostedView: hosted, isSelected: true)
        #expect(window.makeFirstResponder(other))
        container.update(hostedView: hosted, isSelected: false)
        #expect(window.firstResponder === other)
    }

    /// A tab shown while the Terminal tool window is hidden (an ancestor hidden) does not take focus: keys would go
    /// to an invisible terminal.
    @Test func selectedTabInAHiddenPanelDoesNotTakeFocus() {
        let panel = NSView(frame: Constants.windowFrame)
        panel.isHidden = true
        window.contentView?.addSubview(panel)
        #expect(window.makeFirstResponder(other))
        let container = TerminalHostContainerView(frame: Constants.windowFrame)
        panel.addSubview(container)
        container.update(hostedView: FocusableView(), isSelected: true)
        #expect(window.firstResponder === other)
    }
}

/// A view that counts how often AppKit asks it to take the keyboard.
private final class KeyLoopSpyView: NSView {
    var askedCount = 0

    override var acceptsFirstResponder: Bool {
        askedCount += 1
        return true
    }
}
