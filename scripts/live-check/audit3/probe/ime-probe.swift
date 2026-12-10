// BASICS3 T21 probe (hosted runner only, never on a person's Mac): a window whose view is an NSTextInputClient that
// logs every call the input method makes. Usage: ime-probe <kite|rich|a|v|c|...> <seconds> <x> <y>. "kite" answers like
// Kite's old terminal view (no marked-text attributes, no attributedString(), characterIndex NSNotFound); "rich" answers
// like a text view; otherwise each letter turns on one text-view answer: a attributedString(), v marked-text attributes,
// c characterIndex at the caret. The buffer and every call go to stdout; the window sits at x, y (top-left, screen points).
import AppKit

final class ProbeView: NSView, NSTextInputClient {
    var rich = false
    var hasDocument = false
    var hasAttributes = false
    var hasIndex = false
    var text = ""
    var marked = ""
    var markedSel = NSRange(location: 0, length: 0)
    override var acceptsFirstResponder: Bool { true }
    func log(_ line: String) { print("probe: \(line)"); fflush(stdout) }
    override func keyDown(with event: NSEvent) {
        log("keyDown \(event.keyCode) chars=\(event.characters ?? "") flags=\(event.modifierFlags.rawValue)")
        let handled = inputContext?.handleEvent(event) ?? false
        log("  handled=\(handled) text=[\(text)] marked=[\(marked)]")
    }
    var caret: Int { text.utf16.count }
    func plain(_ s: Any) -> String { (s as? NSAttributedString)?.string ?? (s as? String) ?? "" }
    func insertText(_ string: Any, replacementRange: NSRange) {
        let s = plain(string)
        log("insertText [\(s)] repl=\(replacementRange)")
        var t = text as NSString
        if replacementRange.location != NSNotFound, NSMaxRange(replacementRange) <= t.length {
            t = t.replacingCharacters(in: replacementRange, with: s) as NSString
        } else {
            t = t.appending(s) as NSString
        }
        text = t as String
        marked = ""
    }
    override func doCommand(by selector: Selector) { log("doCommand \(selector)") }
    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        let s = plain(string)
        log("setMarkedText [\(s)] sel=\(selectedRange) repl=\(replacementRange)")
        marked = s
        markedSel = selectedRange
    }
    func unmarkText() {
        log("unmarkText [\(marked)]")
        text += marked
        marked = ""
    }
    func selectedRange() -> NSRange {
        let r = marked.isEmpty ? NSRange(location: caret, length: 0)
            : NSRange(location: caret + markedSel.location, length: markedSel.length)
        log("selectedRange -> \(r)")
        return r
    }
    func markedRange() -> NSRange {
        let r = marked.isEmpty ? NSRange(location: NSNotFound, length: 0)
            : NSRange(location: caret, length: marked.utf16.count)
        log("markedRange -> \(r)")
        return r
    }
    func hasMarkedText() -> Bool {
        log("hasMarkedText -> \(!marked.isEmpty)")
        return !marked.isEmpty
    }
    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        let all = (text + marked) as NSString
        let clipped = NSIntersectionRange(range, NSRange(location: 0, length: all.length))
        let out = all.substring(with: clipped)
        log("attributedSubstring \(range) -> [\(out)] \(clipped)")
        actualRange?.pointee = clipped
        return NSAttributedString(string: out)
    }
    func validAttributesForMarkedText() -> [NSAttributedString.Key] {
        log("validAttributesForMarkedText")
        return hasAttributes ? [.underlineStyle, .underlineColor, .markedClauseSegment] : []
    }
    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        log("firstRect \(range)")
        return window?.convertToScreen(NSRect(x: 20, y: 20, width: 10, height: 16)) ?? .zero
    }
    func characterIndex(for point: NSPoint) -> Int {
        log("characterIndex \(point)")
        return hasIndex ? caret : NSNotFound
    }
    override func responds(to selector: Selector!) -> Bool {
        let name = NSStringFromSelector(selector)
        if !hasDocument, name == "attributedString" { return false }
        let answer = super.responds(to: selector)
        if name.contains("ttributed") || name.contains("ocument") || name.contains("ark") { log("respondsTo \(name) -> \(answer)") }
        return answer
    }
    @objc func attributedString() -> NSAttributedString {
        log("attributedString -> [\(text)]")
        return NSAttributedString(string: text + marked)
    }
    override func mouseDown(with event: NSEvent) { window?.makeFirstResponder(self) }
}

let args = CommandLine.arguments
let mode = args.count > 1 ? args[1] : "kite"
let seconds = args.count > 2 ? Double(args[2]) ?? 30 : 30
let x = args.count > 3 ? Double(args[3]) ?? 100 : 100
let y = args.count > 4 ? Double(args[4]) ?? 100 : 100
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let screen = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1024, height: 768)
let window = NSWindow(contentRect: NSRect(x: x, y: screen.height - y - 200, width: 300, height: 200),
                      styleMask: [.titled], backing: .buffered, defer: false)
window.title = "imeprobe-\(mode)"
let view = ProbeView(frame: NSRect(x: 0, y: 0, width: 300, height: 200))
view.rich = mode == "rich"
view.hasDocument = view.rich || (mode != "kite" && mode.contains("a"))
view.hasAttributes = view.rich || (mode != "kite" && mode.contains("v"))
view.hasIndex = view.rich || (mode != "kite" && mode.contains("c"))
window.contentView = view
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(view)
app.activate(ignoringOtherApps: true)
print("probe: started \(mode) at \(window.frame)"); fflush(stdout)
DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
    print("probe: final text=[\(view.text)] marked=[\(view.marked)]"); fflush(stdout)
    exit(0)
}
app.run()
