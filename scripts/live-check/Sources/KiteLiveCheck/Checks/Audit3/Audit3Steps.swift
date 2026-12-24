import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// The steps of an `A3.script` file. Names are matched against an element's title, description (label), identifier,
/// help or value; the copy's focused window is searched first, then every other window.
///
///     project <fixture> | close <fixture> | menu File > New Window | menudump <top menu>
///     key cmd+shift+o | keys down 3 | shiftshift | type <text> | wait <ms>
///     press <name> | pressprefix <name> (the first match with AXPress) | click <name>
///     showmenu <name> | showmenuprefix <name prefix> | pick <menu item title>
///     selectrow <name prefix> (selects the row holding it: AXSelected, no pointer)
///     drag <name> -> <target> | rightclick <name prefix> | clickat <name> = dx,dy (real pointer, classic only)
///     pick <title> | pick <submenu> > <title>
///     setvalue <name> = <text> | focus | tabwalk <count> | windows | extras | pressextra
///     texts <label> | outline <label> | dump <label> | shot <label> | shotwin <title part>
///     relaunch [light|dark] [en|vi] | sh <command run in the fixtures folder>
///     expect-text <text> | expect-no-text <text> | expect-window <title part> | expect-focus <text>
///     expect-quicklook <file> [= <word>] | expect-no-quicklook | keystate <label> (`+QuickLook`, TREEQL)
///     termtext | expect-term | expect-no-term | termclick | termcmdclick | fullscreen | updaterelaunch (`+CrossMode`)
///     stub | cue | attention | expect-board | expect-panel | expect-status | expect-marks | expect-dock
///     expect-focused-tab | openrow | clickrow | panelrow | rowaction | timed-click (`+Attention`)
///     windowbutton | otherapp | dockclick | openapp | dropdock | expect-front | expect-shown (`+Dock`)
///     termdoubleclick | termdrag | expect-selected | expect-finder | closefinder (`+Finder`)
///     row | hkey | htype | hclick | hdrag | expect-sh | expect-sel | expect-clip | expect-on … (`+Basics`)
@MainActor
struct Audit3Steps {
    let context: CheckContext

    var gate: InputGate {
        context.gate
    }

    func run(_ line: String, verdict: inout EditorVerdict) async throws {
        let (verb, rest) = Self.split(line)
        switch verb {
        case "project": try await EditorDriver(context: context).openProject(rest)
        case "close": try await EditorDriver(context: context).closeProject(rest)
        case "menu": try gate.pressMenuItem(rest.components(separatedBy: " > "))
        case "menudump": menuDump(rest)
        case "key": try await key(rest, times: 1)
        case "keys":
            let parts = rest.split(separator: " ").map(String.init)
            try await key(parts.first ?? "", times: Int(parts.last ?? "1") ?? 1)
        case "shiftshift": try await shiftShift()
        case "type": try await gate.type(rest)
        case "wait": try await Waiter.pause(.milliseconds(Int(rest) ?? 500))
        case "press": try gate.press(require(rest, prefix: false, pressable: true))
        case "pressprefix": try gate.press(require(rest, prefix: true, pressable: true))
        case "selectrow": try await selectRow(rest)
        case "click": try await click(rest)
        case "drag": try await dragTo(rest)
        case "rightclick": try await rightClick(rest)
        case "clickat": try await clickAt(rest)
        case "showmenu": try await showMenu(rest)
        case "showmenuprefix": try await showMenu(rest, prefix: true)
        case "pick": try pick(rest)
        case "setvalue": try setValue(rest)
        case "axaction": try axAction(rest)
        case "focus": context.log("focus: \(describeFocus())")
        case "tabwalk": try await tabWalk(Int(rest) ?? 8)
        case "windows": logWindows()
        default: try await runGroups(verb, rest, verdict: &verdict)
        }
        try await Waiter.pause(Self.stepGap)
    }

    /// The verbs of the step groups (readouts, Quick Look, basics, cross mode) in turn, else an expectation.
    private func runGroups(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws {
        if try await runReadout(verb, rest) {
            return
        }
        if runQuickLook(verb, rest, verdict: &verdict) {
            return
        }
        if try await runBasics(verb, rest, verdict: &verdict) {
            return
        }
        if try await !runCrossMode(verb, rest, verdict: &verdict) {
            try expectation(verb, rest, verdict: &verdict)
        }
    }

    /// The menu bar extras, readouts, pictures, relaunch and shell verbs; false for any other verb.
    private func runReadout(_ verb: String, _ rest: String) async throws -> Bool {
        switch verb {
        case "extras":
            let items = context.app.element("AXExtrasMenuBar")?.children ?? []
            context
                .log("menu bar extras: " +
                    (items.isEmpty ? "(none)" : items.map { AXTreeDump.describe($0) }.joined(separator: " | ")))
        case "pressextra": // The copy's menu bar status item (AXPress opens its panel).
            guard let item = context.app.element("AXExtrasMenuBar")?.children.first else {
                throw EditorCheckError.notFound("the copy's menu bar status item")
            }
            try gate.press(item)
        case "texts": readout(rest, values: true)
        case "outline": context.log(WindowOutline(context: context).record(focusedWindow, reason: rest))
        case "dump": dump(rest)
        case "shot": await shot(rest, window: nil)
        case "shotwin": await shot(rest, window: rest)
        case "relaunch": try await relaunch(rest)
        case "sh": try await shell(rest)
        default: return false
        }
        return true
    }

    static let stepGap: Duration = .milliseconds(250)

    static func split(_ line: String) -> (String, String) {
        guard let space = line.firstIndex(of: " ") else { return (line, "") }
        return (String(line[..<space]), String(line[line.index(after: space)...]).trimmingCharacters(in: .whitespaces))
    }

    private func expectation(_ verb: String, _ rest: String, verdict: inout EditorVerdict) throws {
        switch verb {
        case "expect-text":
            verdict.expect(allTexts().contains { $0.contains(rest) }, "a text containing \"\(rest)\" shows")
        case "expect-no-text":
            verdict.expect(!allTexts().contains { $0.contains(rest) }, "no text containing \"\(rest)\" shows")
        case "expect-window":
            verdict.expect(context.app.windows.contains { ($0.title ?? "").contains(rest) }, "a window \"\(rest)\"")
        case "expect-focus":
            let focus = describeFocus()
            verdict.expect(focus.contains(rest), "focus on \"\(rest)\" (is: \(focus))")
        case "note": verdict.note(rest)
        case "require-text":
            // A safety stop: the rest of the walk must not run unless this text shows (e.g. a custom agent is set).
            guard allTexts().contains(where: { $0.contains(rest) }) else {
                throw InputGateError.runAborted("require-text: \"\(rest)\" does not show; walk stopped")
            }
        default: throw EditorCheckError.notFound("step verb \(verb)")
        }
    }

    // MARK: Lookup

    var focusedWindow: AXElement? {
        context.app.element(kAXFocusedWindowAttribute)
    }

    var orderedWindows: [AXElement] {
        let windows = context.app.windows
        guard let focused = focusedWindow else { return windows }
        return [focused] + windows.filter { !CFEqual($0.raw, focused.raw) }
    }

    /// `name`, or `AXRole:name` to match only elements of that role. `pressable`: only an element with AXPress (so a
    /// switch, not the static text of its title).
    func find(_ spec: String, prefix: Bool, pressable: Bool = false) -> AXElement? {
        var role: String?
        var name = spec
        if spec.hasPrefix("AX"), let colon = spec.firstIndex(of: ":") {
            role = String(spec[..<colon])
            name = String(spec[spec.index(after: colon)...])
        }
        for window in orderedWindows {
            let hit = EditorAX.first(under: window) { element in
                if let role, element.role != role {
                    return false
                }
                if pressable, !element.actionNames.contains(kAXPressAction) {
                    return false
                }
                let names = [element.title, element.label, element.identifier, element.help, element.valueText]
                return names.compactMap(\.self).contains { prefix ? $0.hasPrefix(name) : $0 == name }
            }
            if let hit {
                return hit
            }
        }
        return nil
    }

    func require(_ name: String, prefix: Bool, pressable: Bool = false) throws -> AXElement {
        guard let element = find(name, prefix: prefix, pressable: pressable) else {
            context.log(WindowOutline(context: context).record(focusedWindow, reason: "not found: \(name)"))
            throw EditorCheckError.notFound(name)
        }
        return element
    }

    func allTexts() -> [String] {
        let support = AuditBasicSupport(context: context)
        return context.app.windows.flatMap { support.texts(in: $0) }
    }

    /// The app's focused element; when that is a SwiftUI hosting group, also the element inside it that reports
    /// `AXFocused` (SwiftUI's own keyboard focus, which assistive apps follow by that attribute).
    func describeFocus() -> String {
        guard let focused = context.app.focusedElement else { return "(none)" }
        let frame = EditorAX.frame(focused)
            .map { " frame=\(Int($0.minX)),\(Int($0.minY)) \(Int($0.width))x\(Int($0.height))" }
        var text = AXTreeDump.describe(focused, values: true) + (frame ?? "")
        if focused.subrole == "AXHostingView" || focused.role == kAXGroupRole,
           let inner = EditorAX.first(
               under: focused,
               { $0.bool(kAXFocusedAttribute) == true && !CFEqual($0.raw, focused.raw) }
           )
        {
            text += " → AXFocused: " + AXTreeDump.describe(inner, values: true)
        }
        return text
    }
}
