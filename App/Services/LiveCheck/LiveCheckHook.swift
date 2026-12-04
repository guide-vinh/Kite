#if DEBUG
import AppKit
import os

/// LIVEFREE: the live-check harness's command channel into its renamed copy, so checks run while the person keeps
/// using the Mac (no global synthetic input, no activation). Debug builds only: this file is compiled out of Release
/// (`scripts/check-livecheck-hooks.sh` checks the Release app has none of it). It starts only when the launch arguments
/// hold `LiveCheckHookPolicy.launchArgument` AND the bundle id is the live-check copy's
/// (`LiveCheckHookPolicy.isCopy`), so Kite itself never listens.
///
/// Commands arrive as distributed notifications named `<bundle id>.liveCheck.command` carrying this process's PID
/// (any other PID is ignored). Each is answered with `<bundle id>.liveCheck.reply` (`LiveCheckHookReply`):
/// - `key`: one key stroke (key code, modifier flags, characters) as an `NSEvent` made in this process. A stroke with
///   ⌘ goes to the main menu as a key equivalent while the app is active, as AppKit does first for a real key; while
///   it is not, the menu's items would do nothing (no key window), so `LiveCheckKeyActions` runs the keymap's action
///   for it. Any other stroke goes to the target window (`sendEvent`), so it reaches the window's first responder.
/// - `text`: each character as a key-down/key-up pair through the target window, as typing would.
/// The target window is the app's frontmost visible window, its sheet when one is attached. Nothing typed is
/// logged (only the command kind and the outcome).
@MainActor
final class LiveCheckHook: NSObject {
    private let names: LiveCheckHookNames
    private let keyActions: LiveCheckKeyActions
    private let logger: Logger

    private init(names: LiveCheckHookNames, keyActions: LiveCheckKeyActions, logger: Logger) {
        self.names = names
        self.keyActions = keyActions
        self.logger = logger
        super.init()
    }

    /// The hook when this launch asks for it (launch argument and copy bundle id), `nil` otherwise.
    static func installIfRequested(
        bundle: Bundle, arguments: [String], keyActions: LiveCheckKeyActions, logger: Logger
    ) -> LiveCheckHook? {
        guard let bundleID = bundle.bundleIdentifier,
              LiveCheckHookPolicy.isEnabled(bundleID: bundleID, arguments: arguments)
        else { return nil }
        let hook = LiveCheckHook(names: LiveCheckHookNames(bundleID: bundleID), keyActions: keyActions, logger: logger)
        DistributedNotificationCenter.default().addObserver(
            hook, selector: #selector(receive(_:)), name: hook.names.command, object: nil,
            suspensionBehavior: .deliverImmediately
        )
        logger.info("Live-check hook listening")
        return hook
    }

    @objc private func receive(_ notification: Notification) {
        guard let command = LiveCheckHookCommand(userInfo: notification.userInfo),
              command.pid == ProcessInfo.processInfo.processIdentifier
        else { return }
        let outcome = perform(command)
        logger.info("Live-check hook: \(command.kind.rawValue, privacy: .public) → \(outcome.detail, privacy: .public)")
        DistributedNotificationCenter.default().postNotificationName(
            names.reply, object: nil, userInfo: outcome.userInfo(id: command.id), deliverImmediately: true
        )
    }

    private func perform(_ command: LiveCheckHookCommand) -> LiveCheckHookReply {
        guard let window = Self.targetWindow() else {
            return LiveCheckHookReply(isDone: false, detail: "no visible window")
        }
        switch command.kind {
        case .key:
            return sendKey(command, to: window)
        case .text:
            for character in command.characters {
                let text = String(character)
                post(keyCode: 0, flags: [], characters: text, ignoring: text, to: window)
            }
            return LiveCheckHookReply(isDone: true, detail: "typed \(command.characters.count) characters")
        }
    }

    private func sendKey(_ command: LiveCheckHookCommand, to window: NSWindow) -> LiveCheckHookReply {
        let flags = NSEvent.ModifierFlags(rawValue: command.modifierFlags)
        guard flags.contains(.command) else {
            post(
                keyCode: command.keyCode, flags: flags, characters: command.characters,
                ignoring: command.charactersIgnoringModifiers, to: window
            )
            return LiveCheckHookReply(isDone: true, detail: "key sent to the window \(Self.describe(window))")
        }
        guard let event = Self.keyEvent(
            .keyDown, keyCode: command.keyCode, flags: flags, characters: command.characters,
            ignoring: command.charactersIgnoringModifiers, window: window
        ) else { return LiveCheckHookReply(isDone: false, detail: "no event") }
        if NSApp.isActive {
            let isTaken = NSApp.mainMenu?.performKeyEquivalent(with: event) == true
                || window.performKeyEquivalent(with: event)
            return LiveCheckHookReply(isDone: isTaken, detail: isTaken ? "key equivalent" : "no item took the key")
        }
        guard let action = keyActions.action(
            key: command.charactersIgnoringModifiers, keyCode: command.keyCode, flags: flags
        ) else {
            return LiveCheckHookReply(isDone: false, detail: "the keymap binds no action to the key")
        }
        return keyActions.perform(action, in: window)
    }

    private func post(keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String, ignoring: String,
                      to window: NSWindow) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = Self.keyEvent(
                type, keyCode: keyCode, flags: flags, characters: characters, ignoring: ignoring, window: window
            ) else { continue }
            window.sendEvent(event)
        }
    }

    private static func keyEvent(
        _ type: NSEvent.EventType, keyCode: UInt16, flags: NSEvent.ModifierFlags, characters: String,
        ignoring: String, window: NSWindow
    ) -> NSEvent? {
        NSEvent.keyEvent(
            with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: ignoring, isARepeat: false, keyCode: keyCode
        )
    }

    /// Which window took a key and who had the keyboard there (type names only, never titles or text): "KiteWindow,
    /// first responder EditorTextView".
    private static func describe(_ window: NSWindow) -> String {
        let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
        return "\(String(describing: type(of: window))), first responder \(responder)"
    }

    /// The frontmost visible window of the app (AppKit's front-to-back order), its sheet when it has one.
    private static func targetWindow() -> NSWindow? {
        target(in: NSApp.orderedWindows)
    }

    /// The first of `windows` (front to back) that could be the main window, as a real key goes to the key window:
    /// panels and helper windows that never become main are skipped. AUDITFIX: with text selected, the system's
    /// Writing Tools button (`WTAffordanceWindow`) is in front of the project window and took the keys meant for the
    /// editor (the "first Return lost" of AUDITBASIC).
    static func target(in windows: [NSWindow]) -> NSWindow? {
        let window = windows.first { $0.isVisible && !($0 is NSPanel) && $0.canBecomeMain }
        return window?.attachedSheet ?? window
    }
}
#endif
