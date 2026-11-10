import AppKit
import TerminalCore
import TerminalInputFixtures
@testable import TerminalKit
import Testing

/// Drives the REAL own-terminal view (`TerminalGridView`, Kite Sky theme) as the content view and first responder of
/// an `NSWindow`, and records every byte it sends through `onInput`. Events are built like step 10's harness and
/// delivered to `view.keyDown(with:)`, so `interpretKeyEvents` → `NSTextInputClient` runs unchanged. Nothing is
/// posted to the system and no other app receives input.
///
/// Kitty keyboard modes: the mode's push sequence (`CSI > 1 u` / `CSI > 5 u`) is fed into the engine first. The
/// emulator has no kitty keyboard mode yet (T14), so those runs prove that the bytes stay identical.
@MainActor
final class GridInputHarness {
    static let frame = NSRect(x: 0, y: 0, width: 640, height: 240)
    static let columns = 80
    static let rows = 24
    static let deleteKeyCode: UInt16 = 51
    static let deleteCharacter = "\u{7F}"
    static let noReplacement = NSRange(location: NSNotFound, length: 0)

    let engine: TerminalEngine
    let view: TerminalGridView
    let window: NSWindow
    private(set) var bytes: [UInt8] = []

    init(mode: IMEKeyboardMode = .legacy, pasteboard: NSPasteboard = .general) throws {
        _ = NSApplication.shared
        engine = TerminalEngine(columns: Self.columns, rows: Self.rows)
        view = try TerminalGridView(
            engine: engine,
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(.light),
            logger: TerminalTestSupport.logger,
            reduceMotion: { false },
            workspaceNotifications: NotificationCenter(),
            pasteboard: pasteboard
        )
        ScrollerStylePin.pin(view)
        window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.makeFirstResponder(view)
        view.onInput = { [weak self] sent in
            self?.bytes += sent
        }
        if let push = Self.pushSequence(mode) {
            feed(push)
        }
    }

    deinit {
        MainActor.assumeIsolated {
            window.orderOut(nil)
        }
    }

    static func pushSequence(_ mode: IMEKeyboardMode) -> String? {
        switch mode {
        case .legacy: nil
        case .kitty1: "\u{1B}[>1u"
        case .kitty5: "\u{1B}[>5u"
        }
    }

    /// Feeds program output into the engine and takes the frame, so the view's cursor and rows are current.
    func feed(_ text: String) {
        engine.feed(Array(text.utf8))
        view.renderNextFrame()
    }

    func clearBytes() {
        bytes.removeAll()
    }

    /// An `NSEvent.keyEvent` key-down; `characters == charactersIgnoringModifiers` unless `ignoring` is given.
    func appKitEvent(
        _ text: String, ignoring: String? = nil, keyCode: UInt16 = 0, modifiers: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
        try #require(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber,
            context: nil,
            characters: text,
            charactersIgnoringModifiers: ignoring ?? text,
            isARepeat: false,
            keyCode: keyCode
        ))
    }

    /// OpenKey's construction: a `CGEvent` (never posted) with the Unicode string ALWAYS set, converted by AppKit.
    /// Without the string an in-process conversion is swallowed by the input context for every key, which a real
    /// keyboard never does (step 10 report, "harness limit").
    func coreGraphicsEvent(_ text: String, keyCode: UInt16) throws -> NSEvent {
        let cgEvent = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
        let units = Array(text.utf16)
        cgEvent.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
        return try #require(NSEvent(cgEvent: cgEvent))
    }

    func keyDown(
        _ text: String, ignoring: String? = nil, keyCode: UInt16 = 0, modifiers: NSEvent.ModifierFlags = []
    ) throws {
        try view.keyDown(with: appKitEvent(text, ignoring: ignoring, keyCode: keyCode, modifiers: modifiers))
    }

    /// Delivers OpenKey-style steps, building every event with `builder`.
    func play(_ steps: [IMEStep], builder: IMEEventBuilder) throws {
        for step in steps {
            switch step {
            case let .physical(text, keyCode):
                try deliver(text, keyCode: keyCode, builder: builder)
            case let .synthetic(text):
                try deliver(text, keyCode: 0, builder: builder)
            case let .backspace(count):
                for _ in 0 ..< count {
                    try deliver(Self.deleteCharacter, keyCode: Self.deleteKeyCode, builder: builder)
                }
            }
        }
    }

    private func deliver(_ text: String, keyCode: UInt16, builder: IMEEventBuilder) throws {
        switch builder {
        case .appKit:
            try keyDown(text, keyCode: keyCode)
        case .coreGraphics:
            try view.keyDown(with: coreGraphicsEvent(text, keyCode: keyCode))
        }
    }
}
