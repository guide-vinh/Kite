#if DEBUG
    import AppKit
    import os

    /// LIVEFREE: the live-check harness's command channel into its renamed copy, so checks run while the person keeps
    /// using the Mac (no global synthetic input, no activation). Debug builds only: this file is compiled out of
    /// Release (`scripts/check-livecheck-hooks.sh` checks the Release app has none of it). It starts only when the
    /// launch arguments hold `LiveCheckHookPolicy.launchArgument` AND the bundle id is the live-check copy's
    /// (`LiveCheckHookPolicy.isCopy`), so Kite itself never listens.
    ///
    /// Commands arrive as distributed notifications named `<bundle id>.liveCheck.command` carrying this process's PID
    /// (any other PID is ignored). Each is answered with `<bundle id>.liveCheck.reply` (`LiveCheckHookReply`):
    /// - `key`: one key stroke (key code, modifier flags, characters) as an `NSEvent` made in this process. A stroke
    ///   with ⌘ goes to the main menu as a key equivalent while the app is active, as AppKit does first for a real key;
    ///   while it is not, the menu's items would do nothing (no key window), so `LiveCheckKeyActions` runs the keymap's
    ///   action for it. Any other stroke goes to the target window (`sendEvent`), so it reaches the window's first
    ///   responder.
    /// - `text`: each character as a key-down/key-up pair through the target window, as typing would.
    /// - `updateRelaunch`: the update relaunch as Sparkle runs it after "Install and Relaunch", without installing
    ///   anything (`LiveCheckUpdateRelaunch`): the app's postpone question (UPDATEWAIT), then the relaunch notice
    ///   (AUTORESUME) and a normal quit; the harness launches the copy again.
    /// - `sheetButton`: clicks the visible sheet's button with the given title (a quit question's Terminate).
    /// - `windowButton`: clicks the button with the given title in any visible window, sheets first (SPARKLEINSTALL:
    ///   Sparkle's Install Update and Install and Relaunch).
    /// - `checkForUpdates`: Check for Updates… of the real updater (SPARKLEINSTALL; the copy's local feed).
    /// - `pasteImage`: a PNG (base64) pasted into the Chat composer with the keyboard, through a private pasteboard
    ///   made for the command and released after it; the general pasteboard is never read or written.
    /// - `click`: a click at a global point handed to the view under it, without the window server
    ///   (`LiveCheckViewClick`).
    /// The target window is the app's frontmost visible window, its sheet when one is attached. Nothing typed is
    /// logged (only the command kind and the outcome).
    @MainActor
    final class LiveCheckHook: NSObject {
        private let names: LiveCheckHookNames
        private let keyActions: LiveCheckKeyActions
        private let updateRelaunch: LiveCheckUpdateRelaunch?
        private let logger: Logger

        private init(
            names: LiveCheckHookNames, keyActions: LiveCheckKeyActions, updateRelaunch: LiveCheckUpdateRelaunch?,
            logger: Logger
        ) {
            self.names = names
            self.keyActions = keyActions
            self.updateRelaunch = updateRelaunch
            self.logger = logger
            super.init()
        }

        /// The hook when this launch asks for it (launch argument and copy bundle id), `nil` otherwise.
        static func installIfRequested(
            bundle: Bundle, arguments: [String], keyActions: LiveCheckKeyActions,
            updateRelaunch: LiveCheckUpdateRelaunch? = nil, logger: Logger
        ) -> LiveCheckHook? {
            guard let bundleID = bundle.bundleIdentifier,
                  LiveCheckHookPolicy.isEnabled(bundleID: bundleID, arguments: arguments)
            else { return nil }
            let hook = LiveCheckHook(
                names: LiveCheckHookNames(bundleID: bundleID), keyActions: keyActions, updateRelaunch: updateRelaunch,
                logger: logger
            )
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
            logger
                .info(
                    "Live-check hook: \(command.kind.rawValue, privacy: .public) → \(outcome.detail, privacy: .public)"
                )
            DistributedNotificationCenter.default().postNotificationName(
                names.reply, object: nil, userInfo: outcome.userInfo(id: command.id), deliverImmediately: true
            )
        }

        private func perform(_ command: LiveCheckHookCommand) -> LiveCheckHookReply {
            switch command.kind {
            case .updateRelaunch:
                return updateRelaunch?.run() ?? LiveCheckHookReply(isDone: false, detail: "no updater view model")
            case .checkForUpdates:
                return updateRelaunch?.checkForUpdates() ?? LiveCheckHookReply(
                    isDone: false,
                    detail: "no updater view model"
                )
            case .windowButton:
                return Self.pressWindowButton(titled: command.characters)
            case .key, .text, .sheetButton, .pasteImage, .click:
                break
            }
            guard let window = Self.targetWindow() else {
                return LiveCheckHookReply(isDone: false, detail: "no visible window")
            }
            switch command.kind {
            case .key:
                return sendKey(command, to: window)
            case .updateRelaunch, .checkForUpdates, .windowButton:
                return LiveCheckHookReply(isDone: false, detail: "handled before the window")
            case .sheetButton:
                return Self.pressSheetButton(titled: command.characters)
            case .pasteImage:
                return Self.pasteImage(base64: command.characters, in: window)
            case .click:
                return LiveCheckViewClick.click(
                    at: command.characters, flags: NSEvent.ModifierFlags(rawValue: command.modifierFlags), in: window
                )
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
                return sendPlainKey(command, flags: flags, to: window)
            }
            guard let event = Self.keyEvent(
                .keyDown, keyCode: command.keyCode, flags: flags, characters: command.characters,
                ignoring: command.charactersIgnoringModifiers, window: window
            ) else { return LiveCheckHookReply(isDone: false, detail: "no event") }
            if NSApp.isActive {
                // MAXRESTORE: which of the two took the key, and whether the target window is the key one (a SwiftUI
                // menu item acts on the key window's focused values), so a key that did nothing can be told apart.
                let context = "key window \(Self.keyWindowRelation(to: window)), \(Self.describe(window))"
                if NSApp.mainMenu?.performKeyEquivalent(with: event) == true {
                    return LiveCheckHookReply(isDone: true, detail: "key equivalent: main menu; \(context)")
                }
                let isTaken = window.performKeyEquivalent(with: event)
                return LiveCheckHookReply(
                    isDone: isTaken,
                    detail: (isTaken ? "key equivalent: window" : "no item took the key") + "; \(context)"
                )
            }
            guard let action = keyActions.action(
                key: command.charactersIgnoringModifiers, keyCode: command.keyCode, flags: flags
            ) else {
                return LiveCheckHookReply(isDone: false, detail: "the keymap binds no action to the key")
            }
            return keyActions.perform(action, in: window)
        }

        /// A key stroke without ⌘: to the visible sheet's button with that key equivalent, else to the window.
        private func sendPlainKey(
            _ command: LiveCheckHookCommand, flags: NSEvent.ModifierFlags, to window: NSWindow
        ) -> LiveCheckHookReply {
            // A sheet's buttons answer Return and Escape by their key equivalents, which AppKit offers only to the key
            // window and AXPress cannot reach while the app is inactive (UW.wait): the button is clicked directly.
            if let sheet = Self.visibleSheet() {
                guard let button = Self.button(in: sheet, where: { $0.keyEquivalent == command.characters }) else {
                    return LiveCheckHookReply(isDone: false, detail: "no button for the key in the sheet")
                }
                button.performClick(nil)
                return LiveCheckHookReply(isDone: true, detail: "key equivalent in the sheet")
            }
            post(
                keyCode: command.keyCode, flags: flags, characters: command.characters,
                ignoring: command.charactersIgnoringModifiers, to: window
            )
            return LiveCheckHookReply(isDone: true, detail: "key sent to the window \(Self.describe(window))")
        }

        private func post(
            keyCode: UInt16,
            flags: NSEvent.ModifierFlags,
            characters: String,
            ignoring: String,
            to window: NSWindow
        ) {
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

        /// The app's key window relative to `window`: "is the target", "another window" or "none".
        private static func keyWindowRelation(to window: NSWindow) -> String {
            guard let key = NSApp.keyWindow else {
                return "none"
            }
            return key === window ? "is the target" : "another window (\(String(describing: type(of: key))))"
        }

        /// Which window took a key and who had the keyboard there (type names only, never titles or text): "KiteWindow,
        /// first responder EditorTextView".
        private static func describe(_ window: NSWindow) -> String {
            let responder = window.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
            return "\(String(describing: type(of: window))), first responder \(responder)"
        }

        /// The frontmost visible window of the app (AppKit's front-to-back order), its sheet when it has one.
        /// `sheetButton`: clicks the button titled `title` in the visible sheet (a quit question's Terminate, which has
        /// no key equivalent).
        private static func pressSheetButton(titled title: String) -> LiveCheckHookReply {
            guard let sheet = visibleSheet() else {
                return LiveCheckHookReply(isDone: false, detail: "no sheet")
            }
            guard let button = button(in: sheet, where: { $0.title == title }) else {
                return LiveCheckHookReply(isDone: false, detail: "no such button in the sheet")
            }
            button.performClick(nil)
            return LiveCheckHookReply(isDone: true, detail: "sheet button clicked")
        }

        /// `windowButton`: clicks the button titled `title` in the visible windows, sheets first (Sparkle's update
        /// windows).
        private static func pressWindowButton(titled title: String) -> LiveCheckHookReply {
            let windows = NSApp.windows.filter(\.isVisible).sorted { $0.isSheet && !$1.isSheet }
            for window in windows {
                if let button = button(in: window, where: { $0.title == title }) {
                    button.performClick(nil)
                    return LiveCheckHookReply(isDone: true, detail: "window button clicked")
                }
            }
            return LiveCheckHookReply(isDone: false, detail: "no such button in a visible window")
        }

        /// `pasteImage`: the PNG on a pasteboard of its own (`withUniqueName`), pasted by the composer as ⌘V would.
        private static func pasteImage(base64: String, in window: NSWindow) -> LiveCheckHookReply {
            guard let data = Data(base64Encoded: base64) else {
                return LiveCheckHookReply(isDone: false, detail: "no PNG in the command")
            }
            guard let composer = window.firstResponder as? ChatComposerNSTextView else {
                return LiveCheckHookReply(isDone: false, detail: "the Chat composer does not have the keyboard")
            }
            let pasteboard = NSPasteboard.withUniqueName()
            defer { pasteboard.releaseGlobally() }
            pasteboard.clearContents()
            pasteboard.setData(data, forType: .png)
            let taken = composer.pasteImages(from: pasteboard)
            return LiveCheckHookReply(isDone: taken, detail: taken ? "image pasted" : "the composer took no image")
        }

        private static func visibleSheet() -> NSWindow? {
            NSApp.windows.first { $0.isSheet && $0.isVisible }
        }

        /// The first enabled button of `sheet` (or any window; its frame view down) that matches.
        private static func button(in sheet: NSWindow, where matches: (NSButton) -> Bool) -> NSButton? {
            func search(_ view: NSView) -> NSButton? {
                if let button = view as? NSButton, button.isEnabled, matches(button) {
                    return button
                }
                for child in view.subviews {
                    if let found = search(child) {
                        return found
                    }
                }
                return nil
            }
            return (sheet.contentView?.superview ?? sheet.contentView).flatMap(search)
        }

        private static func targetWindow() -> NSWindow? {
            target(in: NSApp.orderedWindows)
        }

        /// The first of `windows` (front to back) that could be the main window, as a real key goes to the key window:
        /// panels and helper windows that never become main are skipped. AUDITFIX: with text selected, the system's
        /// Writing Tools button (`WTAffordanceWindow`) is in front of the project window and took the keys meant for
        /// the editor (the "first Return lost" of AUDITBASIC).
        static func target(in windows: [NSWindow]) -> NSWindow? {
            let window = windows.first { $0.isVisible && !($0 is NSPanel) && $0.canBecomeMain }
            return window?.attachedSheet ?? window
        }
    }
#endif
