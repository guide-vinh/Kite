import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

/// LIVEFREE: `--mode background`, the copy's command channel (`CopyHook`), its key characters, the "needs idle"
/// policy, window coverage, focus-steal attribution and the `LF.*` catalog entries.
struct LiveFreeTests {
    static let ids = ["LF.terms", "LF.chat", "LF.rail", "HUB.dash", "LF.chatsend", "LF.cycle", "LF.curline"]
    static let withManualParts = ["LF.rail", "HUB.dash", "LF.chatsend"]

    /// `<repo>/App/Services/LiveCheck`, found from this file's place.
    static let appHook = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("App/Services/LiveCheck")

    @Test func backgroundModeParsesAndNeverActivates() throws {
        #expect(try RunMode.parse("background") == .background)
        #expect(!RunMode.background.activatesCopy)
        #expect(throws: UsageError.self) { try RunMode.parse("idle") }
    }

    @Test func catalogHasTheThreeChecksAutomated() throws {
        let catalog = CheckCatalog()
        let later = UpdateRelaunchTests.ids.count + AuditBasicCatalogTests.ids.count + IdleWindowTests.ids.count
            + SplitTests.ids.count + 1 // + A3.script
        #expect(Array(catalog.ids.dropLast(later).suffix(Self.ids.count)) == Self.ids)
        for id in Self.ids {
            #expect(try #require(catalog.check(id: id)).requirement == .automated)
        }
    }

    @Test func keyCommandCarriesTheEventFields() throws {
        let info = try #require(CopyHook.keyCommand(KeyStroke(.t, [.control, .command]), id: "x", pid: 42))
        #expect(info[CopyHook.Field.id] as? String == "x")
        #expect((info[CopyHook.Field.pid] as? NSNumber)?.int32Value == 42)
        #expect(info[CopyHook.Field.kind] as? String == "key")
        #expect((info[CopyHook.Field.keyCode] as? NSNumber)?.uint16Value == KeyCode.t.rawValue)
        #expect((info[CopyHook.Field.modifierFlags] as? NSNumber)?.uintValue == (1 << 18 | 1 << 20))
        #expect(info[CopyHook.Field.characters] as? String == "\u{14}")
        #expect(info[CopyHook.Field.charactersIgnoringModifiers] as? String == "t")
        #expect(PropertyListSerialization.propertyList(info, isValidFor: .binary))
    }

    @Test func textCommandIsAPropertyList() {
        let info = CopyHook.textCommand("echo $$", id: "y", pid: 7)
        #expect(info[CopyHook.Field.kind] as? String == "text")
        #expect(info[CopyHook.Field.characters] as? String == "echo $$")
        #expect(PropertyListSerialization.propertyList(info, isValidFor: .binary))
    }

    @Test func keyCharactersFollowAppKit() {
        #expect(KeyCharacters.characters(for: KeyStroke(.c, [.control]))
            == KeyCharacters.Pair(withModifiers: "\u{3}", ignoring: "c"))
        #expect(KeyCharacters.characters(for: KeyStroke(.returnKey))?.withModifiers == "\r")
        #expect(KeyCharacters.characters(for: KeyStroke(.home, [.command]))?.ignoring == "\u{F729}")
        #expect(KeyCharacters.characters(for: KeyStroke(.end, [.command]))?.ignoring == "\u{F72B}")
        #expect(KeyCharacters.characters(for: KeyStroke(.a, [.shift]))?.withModifiers == "A")
        for key in KeyCode.allCases {
            #expect(KeyCharacters.characters(for: KeyStroke(key)) != nil, "\(key)")
        }
    }

    @Test func modifierFlagsAreAppKitsValues() {
        #expect(HookModifierFlags.raw([]) == 0)
        #expect(HookModifierFlags.raw([.command]) == 0x100000)
        #expect(HookModifierFlags.raw([.shift, .option]) == 0x20000 | 0x80000)
        #expect(HookModifierFlags.raw([.control, .function]) == 0x40000 | 0x800000)
    }

    @Test func replyIsReadOnlyForItsOwnID() {
        let info: [AnyHashable: Any] = ["id": "a", "done": NSNumber(value: 1), "detail": "ok"]
        #expect(CopyHook.reply(info, id: "a") == HookReply(isDone: true, detail: "ok"))
        #expect(CopyHook.reply(info, id: "b") == nil)
        #expect(CopyHook.reply(["id": "a"], id: "a") == nil)
        #expect(CopyHook.reply(["id": "a", "done": NSNumber(value: 0)], id: "a")?.isDone == false)
    }

    /// The harness's names and fields are the ones the app's hook reads (App/Services/LiveCheck).
    @Test func namesMatchTheAppsHook() throws {
        func source(_ name: String) throws -> String {
            try String(contentsOf: Self.appHook.appendingPathComponent(name), encoding: .utf8)
        }
        #expect(try source("LiveCheckHookPolicy.swift").contains("\"\(CopyHook.launchArgument)\""))
        let names = try source("LiveCheckHookNames.swift")
        #expect(names.contains(CopyHook.commandName(bundleID: "\\(bundleID)")))
        #expect(names.contains(CopyHook.replyName(bundleID: "\\(bundleID)")))
        let command = try source("LiveCheckHookCommand.swift")
        for field in [
            CopyHook.Field.id, CopyHook.Field.pid, CopyHook.Field.kind, CopyHook.Field.keyCode,
            CopyHook.Field.modifierFlags, CopyHook.Field.characters, CopyHook.Field.charactersIgnoringModifiers,
        ] {
            #expect(command.contains("= \"\(field)\""), "\(field)")
        }
        let reply = try source("LiveCheckHookReply.swift")
        for field in [CopyHook.Field.id, CopyHook.Field.done, CopyHook.Field.detail] {
            #expect(reply.contains("= \"\(field)\""), "\(field)")
        }
    }

    /// Every app file of the hook is compiled only in Debug builds.
    @Test func appHookFilesAreDebugOnly() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: Self.appHook.path)
            .filter { $0.hasSuffix(".swift") }
        #expect(files.count >= 5)
        for file in files {
            let text = try String(contentsOf: Self.appHook.appendingPathComponent(file), encoding: .utf8)
            #expect(text.hasPrefix("#if DEBUG\n"), "\(file)")
            #expect(text.hasSuffix("#endif\n"), "\(file)")
        }
    }

    @Test func onlyPointerPanelAndRaiseNeedIdle() {
        #expect(BackgroundInput.needsIdleReason(.accessibilityAction("AXPress")) == nil)
        #expect(BackgroundInput.needsIdleReason(.accessibilityAction("AXShowMenu")) == nil)
        #expect(BackgroundInput.needsIdleReason(.accessibilityValue("AXFocused")) == nil)
        #expect(BackgroundInput.needsIdleReason(.key) == nil)
        #expect(BackgroundInput.needsIdleReason(.text) == nil)
        for step: BackgroundInput.Step in [
            .accessibilityAction(BackgroundInput.raiseAction), .pointer("click"), .pointer("drag"), .panelServiceKey,
        ] {
            #expect(BackgroundInput.needsIdleReason(step)?.hasPrefix(BackgroundInput.needsIdlePrefix) == true)
        }
    }

    @Test func aDisabledMenuItemNeedsIdle() {
        let reason = BackgroundInput.disabledMenuItemReason(["View", "Scroll to Top"])
        #expect(reason.hasPrefix(BackgroundInput.needsIdlePrefix))
        #expect(reason.contains("View > Scroll to Top"))
    }

    @Test func coverageCountsUncoveredSamples() {
        let window = CGRect(x: 0, y: 0, width: 100, height: 100)
        #expect(WindowCoverage.visibleShare(of: window, under: []) == 1)
        #expect(WindowCoverage.visibleShare(of: window, under: [CGRect(x: -10, y: -10, width: 200, height: 200)]) == 0)
        let half = WindowCoverage.visibleShare(of: window, under: [CGRect(x: 0, y: 0, width: 50, height: 100)])
        #expect(abs(half - 0.5) < 0.001)
        #expect(WindowCoverage.coveredNote(visibleShare: 0) != nil)
        #expect(WindowCoverage.coveredNote(visibleShare: 0.01) == nil)
    }

    @Test func backgroundCaptureNeedsOnlyTheWindowOnScreen() {
        let decide = { (onScreen: Bool) in
            CaptureGuard.decide(
                frontmostBundleID: "com.example.other", copyBundleID: "com.kite.app.agentcheck",
                windowIsOnScreen: onScreen, isBackground: true
            )
        }
        #expect(decide(true) == .capture)
        #expect(decide(false) != .capture)
    }

    @Test func focusStealIsTheStepJustBefore() {
        let soon = Duration.milliseconds(300)
        #expect(FocusStealPolicy.classify(wasCopy: false, isCopy: true, lastStep: "AXPress", sinceLastStep: soon)
            == .takenBy("AXPress"))
        #expect(FocusStealPolicy.classify(
            wasCopy: false, isCopy: true, lastStep: "AXPress", sinceLastStep: Timing.focusStealWindow * 2
        ) == .byThePerson)
        #expect(FocusStealPolicy.classify(wasCopy: false, isCopy: true, lastStep: nil, sinceLastStep: nil)
            == .byThePerson)
        #expect(FocusStealPolicy.classify(wasCopy: true, isCopy: true, lastStep: "x", sinceLastStep: soon) == .none)
        #expect(FocusStealPolicy.classify(wasCopy: false, isCopy: false, lastStep: "x", sinceLastStep: soon) == .none)
    }
}
