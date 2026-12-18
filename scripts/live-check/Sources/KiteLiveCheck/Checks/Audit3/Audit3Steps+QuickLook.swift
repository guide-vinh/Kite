import ApplicationServices
import Foundation
import LiveCheckCore

/// TREEQL: the steps that see the system Quick Look panel of the copy. The panel's AX title is the panel's name
/// ("Quick Look", "Xem Nhanh" in Vietnamese), never the file name, so the file it shows is proven by a text inside the
/// panel (the file name, or a word of its content), or, when the panel shows no text to AX, by the project window's
/// title `<file> — <project>` (the editor follows the tree's selection).
///
///     expect-quicklook <file> [= <word of its content>] (the panel is open and shows that file)
///     expect-no-quicklook (no Quick Look panel is open) | keystate <label> (each window's AXMain and AXFocused)
extension Audit3Steps {
    /// The panel's AX title in the languages the copy runs in (EN, VI).
    private static let quickLookTitles: Set<String> = ["Quick Look", "Xem Nhanh"]
    /// How many of the panel's texts the log gets.
    private static let loggedPanelTexts = 16

    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runQuickLook(_ verb: String, _ rest: String, verdict: inout EditorVerdict) -> Bool {
        switch verb {
        case "expect-quicklook": expectQuickLook(rest, &verdict)
        case "expect-no-quicklook":
            let panel = quickLookPanel()
            verdict.expect(panel == nil, "no Quick Look panel is open (windows: \(windowTitles()))")
        case "keystate":
            let states = context.app.windows.map { window in
                "\"\(window.title ?? "")\" main=\(window.bool(kAXMainAttribute).map(String.init) ?? "-")"
                    + " focused=\(window.bool(kAXFocusedAttribute).map(String.init) ?? "-")"
            }
            context.log("keystate \(rest): \(states.joined(separator: " | ")); focus: \(describeFocus())")
        default: return false
        }
        return true
    }

    /// The copy's Quick Look panel: a window titled with the panel's name, or with the panel's subrole.
    func quickLookPanel() -> AXElement? {
        context.app.windows.first { window in
            Self.quickLookTitles.contains(window.title ?? "") || Self.quickLookTitles.contains(window.subrole ?? "")
        }
    }

    private func expectQuickLook(_ rest: String, _ verdict: inout EditorVerdict) {
        let parts = rest.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        let file = parts.first ?? rest
        let words = [file] + parts.dropFirst()
        guard let panel = quickLookPanel() else {
            verdict.expect(false, "a Quick Look panel shows \(file) (no panel; windows: \(windowTitles()))")
            return
        }
        let texts = AuditBasicSupport(context: context).texts(in: panel).filter { !Self.quickLookTitles.contains($0) }
        context.log("quick look panel texts: \(texts.prefix(Self.loggedPanelTexts).map { "\"\($0)\"" })")
        if !texts.isEmpty {
            let shown = texts.contains { text in words.contains { text.contains($0) } }
            verdict.expect(
                shown,
                "the Quick Look panel shows \(words) (panel texts: \(texts.prefix(Self.loggedPanelTexts)))"
            )
            return
        }
        let titles = windowTitles()
        let proof = titles.contains { $0.hasPrefix("\(file) — ") }
        verdict.expect(
            proof,
            "the Quick Look panel is open (no texts to AX) and the project window shows \(file) (\(titles))"
        )
    }

    private func windowTitles() -> [String] {
        context.app.windows.map { $0.title ?? "" }
    }
}
