import Foundation

/// LIVEFREE: the copy's Debug-only command channel (`LiveCheckHook` in the app). The harness launches the copy with
/// `launchArgument` in `--mode background`; the app listens only then, and only when its bundle id is the copy's.
/// A command is a distributed notification named `<copy bundle id>.liveCheck.command` carrying the copy's PID (any
/// other process ignores it); the app answers `<copy bundle id>.liveCheck.reply` with the same id. Nothing leaves the
/// Mac: distributed notifications are local. These names and fields must match the app's `LiveCheckHookNames`,
/// `LiveCheckHookCommand` and `LiveCheckHookReply` (`CopyHookTests` pins them).
public enum CopyHook {
    public static let launchArgument = "-KiteLiveCheckHook"
    /// SECONDSCREEN: followed by a Quartz display id, the screen the copy places its windows on (the app's
    /// `LiveCheckScreenPolicy`). Passed in every mode when the target is not the main screen (`ScreenSelection`).
    public static let screenArgument = "-KiteLiveCheckScreen"

    /// The copy's live-check arguments: `screen` (`screenArgument` and its display id, or none) first, then
    /// `launchArgument` when `hook`. `launchArgument` takes no value, so it goes last: before `screenArgument` it took
    /// that flag as its value (argument domain pairs) and left the display id alone on the command line, where AppKit
    /// takes it as a file to open at launch, so SwiftUI opened no Welcome window and a relaunch with nothing to
    /// restore showed no window at all (TT.restore, AR.relaunch, LF.terms, SP.relaunch on 2026-12-05).
    public static func copyArguments(screen: [String], hook: Bool, background: Bool = false) -> [String] {
        screen + (background ? [backgroundArgument] : []) + (hook ? [launchArgument] : [])
    }

    /// BOARDCLICK: background mode only; the copy then never makes itself the active app (the app's
    /// `LiveCheckHookPolicy.isBackgroundCopy`), so a row it opens (the A8 timing) takes nobody's focus. Takes no value
    /// and goes before `launchArgument`, which must stay last (see `copyArguments`): a flag followed by a flag is safe.
    public static let backgroundArgument = "-KiteLiveCheckBackground"

    public static func commandName(bundleID: String) -> String {
        "\(bundleID).liveCheck.command"
    }

    public static func replyName(bundleID: String) -> String {
        "\(bundleID).liveCheck.reply"
    }

    /// `userInfo` keys (property-list values only).
    public enum Field {
        public static let id = "id"
        public static let pid = "pid"
        public static let kind = "kind"
        public static let keyCode = "keyCode"
        public static let modifierFlags = "modifierFlags"
        public static let characters = "characters"
        public static let charactersIgnoringModifiers = "charactersIgnoringModifiers"
        public static let done = "done"
        public static let detail = "detail"
    }

    /// A key stroke as the app's `NSEvent`: nil when `KeyCharacters` has no characters for the key.
    public static func keyCommand(_ stroke: KeyStroke, id: String, pid: Int32) -> [String: Any]? {
        guard let characters = KeyCharacters.characters(for: stroke) else { return nil }
        return [
            Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "key",
            Field.keyCode: NSNumber(value: stroke.key.rawValue),
            Field.modifierFlags: NSNumber(value: HookModifierFlags.raw(stroke.modifiers)),
            Field.characters: characters.withModifiers, Field.charactersIgnoringModifiers: characters.ignoring,
        ]
    }

    /// Text typed into the copy's target window, one key event pair per character.
    public static func textCommand(_ text: String, id: String, pid: Int32) -> [String: Any] {
        [Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "text", Field.characters: text]
    }

    /// The update relaunch as Sparkle runs it, without installing (AR.relaunch, UW.wait; the app's
    /// `LiveCheckUpdateRelaunch`).
    public static func updateRelaunchCommand(id: String, pid: Int32) -> [String: Any] {
        [Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "updateRelaunch", Field.characters: ""]
    }

    /// Clicks the copy's visible sheet button titled `title` (AR.relaunch: the quit question's Terminate).
    public static func sheetButtonCommand(_ title: String, id: String, pid: Int32) -> [String: Any] {
        [Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "sheetButton", Field.characters: title]
    }

    /// CHATIMAGE: a PNG pasted into the copy's Chat composer from a private pasteboard the copy makes for it (the
    /// general pasteboard, the person's, is never used); `png` travels as base64.
    public static func pasteImageCommand(png: Data, id: String, pid: Int32) -> [String: Any] {
        [
            Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "pasteImage",
            Field.characters: png.base64EncodedString(),
        ]
    }

    /// IMGLINK: a left click at the global point `point` (Quartz, top-left origin) with `modifiers`, handed by the copy
    /// to the view under it (the app's `LiveCheckViewClick`): no window server event, no activation.
    public static func clickCommand(
        at point: CGPoint, modifiers: KeyModifiers, id: String, pid: Int32
    ) -> [String: Any] {
        [
            Field.id: id, Field.pid: NSNumber(value: pid), Field.kind: "click",
            Field.modifierFlags: NSNumber(value: HookModifierFlags.raw(modifiers)),
            Field.characters: "\(Double(point.x)),\(Double(point.y))",
        ]
    }

    /// The reply to command `id`: `nil` for another command's reply or a malformed one.
    public static func reply(_ userInfo: [AnyHashable: Any]?, id: String) -> HookReply? {
        guard let userInfo, userInfo[Field.id] as? String == id,
              let done = (userInfo[Field.done] as? NSNumber)?.intValue
        else { return nil }
        return HookReply(isDone: done == 1, detail: userInfo[Field.detail] as? String ?? "")
    }
}
