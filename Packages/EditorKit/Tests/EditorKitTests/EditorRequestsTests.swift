import AppKit
@testable import EditorKit
import Testing

/// Selection and focus requests on a buffer, focus reports and editor key commands.
@MainActor
struct EditorRequestsTests {
    private static let longText = (1 ... 400).map { "line \($0)" }.joined(separator: "\n")
    private static let focusTimeout: Duration = .seconds(2)

    /// A view that can take keyboard focus away from the editor.
    private final class OtherView: NSView {
        override var acceptsFirstResponder: Bool {
            true
        }
    }

    /// Polls `condition` on the main actor (the focus report hops one turn) until it holds or the timeout ends.
    private func waitUntil(_ condition: () -> Bool) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now + Self.focusTimeout
        while !condition() {
            guard clock.now < deadline else {
                return false
            }
            try? await Task.sleep(for: .milliseconds(5)) // Cancellation only ends the wait early.
        }
        return true
    }

    private func isVisible(_ range: NSRange, in harness: EditorHarness) -> Bool {
        guard let layoutManager = harness.layoutManager, let container = harness.textView.textContainer else {
            return false
        }
        let glyphs = layoutManager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
        return harness.textView.visibleRect.intersects(rect)
    }

    // MARK: Selection

    @Test func selectionRequestWhileShownSelectsAndScrollsIntoView() {
        let harness = EditorHarness(text: Self.longText)
        defer { harness.close() }
        let target = harness.buffer.range(line: 350, column: 1, length: 4)
        #expect(!isVisible(target, in: harness))

        harness.buffer.requestSelection(target)

        #expect(harness.textView.selectedRange() == target)
        #expect(isVisible(target, in: harness))
        #expect(harness.buffer.pendingSelection == nil)
    }

    @Test func selectionRequestBeforeAnEditorShowsTheBufferIsAppliedOnAttachAndWinsOverTheStoredState() {
        let buffer = EditorBuffer(text: Self.longText)
        buffer.viewState = EditorViewState(selectedRanges: [NSRange(location: 3, length: 0)], scrollOrigin: .zero)
        let target = buffer.range(line: 300, column: 6, length: 3)
        buffer.requestSelection(target)

        let harness = EditorHarness(text: "other")
        defer { harness.close() }
        harness.controller.update(buffer: buffer, configuration: harness.controller.configuration)
        harness.highlight() // The first draw applies a reveal waiting for layout.

        #expect(harness.textView.selectedRange() == target)
        #expect(isVisible(target, in: harness))
    }

    @Test func selectionRequestIsClampedToTheText() {
        let harness = EditorHarness(text: "short")
        defer { harness.close() }
        harness.buffer.requestSelection(NSRange(location: 3, length: 50))
        #expect(harness.textView.selectedRange() == NSRange(location: 3, length: 2))
    }

    // MARK: Focus

    @Test func focusRequestMakesTheTextViewFirstResponder() {
        let harness = EditorHarness(text: "abc")
        defer { harness.close() }
        harness.window.makeFirstResponder(nil)
        harness.buffer.requestFocus()
        #expect(harness.window.firstResponder === harness.textView)
        #expect(!harness.buffer.isFocusRequested)
    }

    @Test func focusRequestBeforeTheEditorIsInAWindowIsAppliedWhenItMovesIntoOne() {
        let buffer = EditorBuffer(text: "abc")
        let controller = EditorController(buffer: buffer, configuration: TestPalette.configuration())
        buffer.requestFocus()
        #expect(buffer.isFocusRequested, "no window yet")
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: EditorHarness.windowSize),
            styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer {
            controller.detach()
            window.close()
        }
        window.contentView = controller.scrollView
        #expect(window.firstResponder === controller.textView)
        #expect(!buffer.isFocusRequested)
    }

    @Test func focusChangesAreReportedOncePerChange() async {
        let harness = EditorHarness(text: "abc")
        defer { harness.close() }
        // The editor and another focusable view side by side (the terminal, the tree).
        let content = NSView(frame: NSRect(origin: .zero, size: EditorHarness.windowSize))
        let other = OtherView(frame: NSRect(x: 0, y: 0, width: 10, height: 10))
        harness.window.contentView = content
        content.addSubview(harness.controller.scrollView)
        content.addSubview(other)
        var reports: [Bool] = []
        harness.controller.onFocusChange = { reports.append($0) }
        #expect(harness.window.makeFirstResponder(other))
        harness.controller.reportFocus() // Already reported as unfocused (before the callback was set): no report.
        #expect(reports.isEmpty)

        #expect(harness.window.makeFirstResponder(harness.textView))
        #expect(await waitUntil { reports.last == true })
        #expect(harness.window.makeFirstResponder(other))
        #expect(await waitUntil { reports.last == false })
        #expect(harness.window.makeFirstResponder(harness.textView))
        #expect(await waitUntil { reports.last == true })
        #expect(reports == [true, false, true])
    }

    // MARK: Key commands

    private func keyDown(_ characters: String, modifiers: NSEvent.ModifierFlags) -> NSEvent? {
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
            characters: characters, charactersIgnoringModifiers: characters, isARepeat: false, keyCode: 48
        )
    }

    @Test func keyCommandsRunForTheirKeysOnly() throws {
        let harness = EditorHarness(text: "abc")
        defer { harness.close() }
        var ran: [String] = []
        harness.textView.keyCommands = [
            EditorKeyCommand(key: "\t", modifiers: [.control]) { ran.append("next") },
            EditorKeyCommand(key: "\t", modifiers: [.control, .shift]) { ran.append("previous") },
        ]
        let backTab = String(utf16CodeUnits: [unichar(NSBackTabCharacter)], count: 1)

        try harness.textView.keyDown(with: #require(keyDown("\t", modifiers: [.control])))
        try harness.textView.keyDown(with: #require(keyDown(backTab, modifiers: [.control, .shift])))
        #expect(ran == ["next", "previous"])
        #expect(harness.buffer.text == "abc", "a handled key types nothing")

        #expect(try !harness.textView.performKeyCommand(for: #require(keyDown("\t", modifiers: []))))
        #expect(try !harness.textView.performKeyCommand(for: #require(keyDown("\t", modifiers: [.control, .option]))))
        #expect(ran == ["next", "previous"])
    }

    /// A ⌘⌫ command named with the backspace character (`KeyEquivalent.delete`) runs for the delete character the ⌫ key
    /// really types, and its Delete Line action edits the text as one key press.
    @Test func commandDeleteCommandMatchesTheTypedDeleteCharacter() throws {
        let harness = EditorHarness(text: "one\ntwo\n")
        defer { harness.close() }
        let backspace = Character(UnicodeScalar(UInt8(NSBackspaceCharacter)))
        let buffer = harness.buffer
        harness.textView.keyCommands = [
            EditorKeyCommand(key: backspace, modifiers: [.command]) { buffer.perform(.deleteLine) },
        ]
        let typed = String(utf16CodeUnits: [unichar(NSDeleteCharacter)], count: 1)
        #expect(try !harness.textView.performKeyCommand(for: #require(keyDown(typed, modifiers: []))), "⌫ alone")
        try harness.textView.keyDown(with: #require(keyDown(typed, modifiers: [.command])))
        #expect(harness.buffer.text == "two\n")
    }
}
