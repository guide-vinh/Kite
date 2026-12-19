#if DEBUG
    import AppKit
    import Foundation
    @testable import Kite
    import Testing

    /// LIVEFREE: the live-check hook starts only in the harness's copy with its argument, reads only well-formed
    /// commands, and maps a ⌘ stroke to its keymap action the way the menu would.
    @MainActor
    struct LiveCheckHookTests {
        @Test func startsOnlyInTheCopyWithTheArgument() {
            let argument = LiveCheckHookPolicy.launchArgument
            #expect(LiveCheckHookPolicy.isEnabled(bundleID: "com.kite.app.agentcheck", arguments: ["x", argument]))
            #expect(!LiveCheckHookPolicy.isEnabled(bundleID: "com.kite.app", arguments: ["x", argument]))
            #expect(!LiveCheckHookPolicy.isEnabled(bundleID: "com.kite.app.agentcheck", arguments: ["x"]))
        }

        /// IDLEWIN: only the copy keeps its own clipboard; Kite itself uses the general pasteboard.
        @Test func onlyTheCopyHasItsOwnClipboard() {
            #expect(LiveCheckHookPolicy.clipboardName(bundleID: "com.kite.app.agentcheck")
                == "com.kite.app.agentcheck" + LiveCheckHookPolicy.clipboardSuffix)
            #expect(LiveCheckHookPolicy.clipboardName(bundleID: "com.kite.app") == nil)
        }

        @Test func notificationNamesAreScopedToTheBundleID() {
            let names = LiveCheckHookNames(bundleID: "com.kite.app.agentcheck")
            #expect(names.command.rawValue == "com.kite.app.agentcheck.liveCheck.command")
            #expect(names.reply.rawValue == "com.kite.app.agentcheck.liveCheck.reply")
        }

        @Test func readsAKeyCommandAndRefusesAMalformedOne() throws {
            let info: [AnyHashable: Any] = [
                "id": "a", "pid": NSNumber(value: 12), "kind": "key", "keyCode": NSNumber(value: 17),
                "modifierFlags": NSNumber(value: NSEvent.ModifierFlags([.control, .command]).rawValue),
                "characters": "\u{14}", "charactersIgnoringModifiers": "t",
            ]
            let command = try #require(LiveCheckHookCommand(userInfo: info))
            #expect(command.kind == .key && command.pid == 12 && command.keyCode == 17)
            #expect(command.charactersIgnoringModifiers == "t")
            #expect(LiveCheckHookCommand(userInfo: ["id": "a", "kind": "key"]) == nil)
            #expect(LiveCheckHookCommand(userInfo: ["id": "a", "pid": NSNumber(value: 1), "kind": "drag",
                                                    "characters": ""]) == nil)
            #expect(LiveCheckHookCommand(userInfo: nil) == nil)
        }

        /// CHATIMAGE: the harness's image paste (`CopyHook.pasteImageCommand`) reads as `pasteImage` with its base64
        /// PNG.
        @Test func readsAnImagePasteCommand() throws {
            let info: [AnyHashable: Any] = [
                "id": "i",
                "pid": NSNumber(value: 3),
                "kind": "pasteImage",
                "characters": "iVBO",
            ]
            let command = try #require(LiveCheckHookCommand(userInfo: info))
            #expect(command.kind == .pasteImage && command.characters == "iVBO")
        }

        /// SPARKLEINSTALL: the harness's Check for Updates… and window button commands read as their kinds.
        @Test func readsTheUpdateInstallCommands() throws {
            let check: [AnyHashable: Any] = [
                "id": "c",
                "pid": NSNumber(value: 4),
                "kind": "checkForUpdates",
                "characters": "",
            ]
            #expect(try #require(LiveCheckHookCommand(userInfo: check)).kind == .checkForUpdates)
            let button: [AnyHashable: Any] = [
                "id": "b", "pid": NSNumber(value: 4), "kind": "windowButton", "characters": "Install Update",
            ]
            let command = try #require(LiveCheckHookCommand(userInfo: button))
            #expect(command.kind == .windowButton && command.characters == "Install Update")
        }

        @Test func replyCarriesItsID() {
            let info = LiveCheckHookReply(isDone: true, detail: "ok").userInfo(id: "z")
            #expect(info["id"] as? String == "z")
            #expect(info["done"] as? Int == 1)
            #expect(info["detail"] as? String == "ok")
        }

        @Test func strokesMapToTheirKeymapActions() {
            for preset in KeymapPreset.allCases {
                let keymap = ShortcutRegistry.keymap(for: preset)
                let actions = LiveCheckKeyActions(keymap: { keymap }, workspaces: { [] })
                for action in [
                    ShortcutAction.moveTerminalTab, .scrollbackTop, .newTerminalTab, .toggleCoordinatorDashboard,
                    .showSessionsBoard,
                ] {
                    guard let shortcut = keymap.shortcut(for: action) else { continue }
                    #expect(
                        actions.action(key: String(shortcut.key), flags: shortcut.modifierFlags) == action,
                        "\(preset) \(action)"
                    )
                }
            }
        }

        @Test func noProjectWindowIsNotDone() {
            let keymap = ShortcutRegistry.keymap(for: .jetBrains)
            let actions = LiveCheckKeyActions(keymap: { keymap }, workspaces: { [] })
            let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            #expect(!actions.perform(.moveTerminalTab, in: window).isDone)
        }

        /// ATTENTION: ⌃⌥⌘S in background mode opens the sessions board's card in the target window's workspace and
        /// closes it again (the menu item's toggle), with nothing activated. Before, it had no background route.
        @Test func sessionsBoardKeyTogglesTheTargetWindowsCard() {
            let workspace = WorkspaceFixture().makeWorkspace(project: URL(filePath: "/tmp/kite-live-board"))
            let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            let identity = ObjectIdentifier(window)
            workspace.hostsWindow = { $0 == identity }
            let keymap = ShortcutRegistry.keymap(for: .jetBrains)
            let actions = LiveCheckKeyActions(keymap: { keymap }, workspaces: { [workspace] })
            #expect(actions.perform(.showSessionsBoard, in: window).isDone)
            #expect(workspace.sessionsBoardCard.isPresented)
            #expect(actions.perform(.showSessionsBoard, in: window).isDone)
            #expect(!workspace.sessionsBoardCard.isPresented)
        }

        /// AUDITFIX: a helper window in front (the system's Writing Tools button over selected text) is not the target;
        /// keys go to the window a real key would reach. Before, the helper took them and the editor's Return was lost.
        @Test func keysSkipAHelperWindowInFront() {
            let offscreen = NSRect(x: -20000, y: -20000, width: 200, height: 100)
            let project = NSWindow(contentRect: offscreen, styleMask: [.titled], backing: .buffered, defer: false)
            let helper = NSWindow(contentRect: offscreen, styleMask: [.borderless], backing: .buffered, defer: false)
            for window in [project, helper] {
                window.isReleasedWhenClosed = false
                window.orderFront(nil)
            }
            defer { [project, helper].forEach { $0.close() } }
            #expect(!helper.canBecomeMain)
            #expect(LiveCheckHook.target(in: [helper, project]) === project)
            #expect(LiveCheckHook.target(in: [project, helper]) === project)
        }
    }
#endif
