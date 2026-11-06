/// The short "decision input" paragraph of the sequence extraction (brief T16 B3), the input to the Shift+Enter /
/// kitty keyboard decision. Built from kinds and counts only. Example:
///
/// `Claude Code pushed kitty keyboard flags: yes (flags 1 ×1); popped: 1; set (CSI = u): none; queried (CSI ? u): 1;
/// modifyOtherKeys (CSI > 4 m): 4;2 ×1; DECCKM set: 0; bracketed paste: set 1, reset 1; focus reporting: set 1,
/// reset 1; synchronized output: set 1, reset 1; Enter-like input: CR 2, LF 0, ESC CR 1, CSI 13;2 u 1,
/// CSI 27;2;13 ~ 1; other kitty-encoded keys (CSI … u): 0.`
enum KeyboardDecisionParagraph {
    private static let enterKinds = [
        ("CR", "c0 CR"), ("LF", "c0 LF"), ("ESC CR", "esc CR"), ("CSI 13;2 u", "csi 13;2 u"),
        ("CSI 27;2;13 ~", "csi 27;2;13 ~"),
    ]
    private static let modeLines = [("bracketed paste", 2004), ("focus reporting", 1004), ("synchronized output", 2026)]

    static func make(output: [String: Int], input: InputKeyInventory) -> String {
        let pushes = parameterCounts(output, kind: "csi > u")
        let sets = parameterCounts(output, kind: "csi = u")
        let modifyOtherKeys = parameterCounts(output, kind: "csi > m")
            .filter { $0.hasPrefix("4;") || $0.hasPrefix("4 ") }
        var parts = [
            "Claude Code pushed kitty keyboard flags: " + (pushes.isEmpty ? "no" : "yes (flags \(list(pushes)))"),
            "popped: \(total(output, kind: "csi < u"))",
            "set (CSI = u): " + (sets.isEmpty ? "none" : list(sets)),
            "queried (CSI ? u): \(output["csi ? u"] ?? 0)",
            "modifyOtherKeys (CSI > 4 m): " + (modifyOtherKeys.isEmpty ? "not set" : list(modifyOtherKeys)),
            "DECCKM set: \(output["csi ? h 1"] ?? 0)",
        ]
        parts += modeLines.map { name, mode in
            "\(name): set \(output["csi ? h \(mode)"] ?? 0), reset \(output["csi ? l \(mode)"] ?? 0)"
        }
        let enter = enterKinds.map { "\($0.0) \(input.counts[$0.1] ?? 0)" }.joined(separator: ", ")
        parts.append("Enter-like input: " + enter)
        let otherKitty = input.counts.filter { $0.key.hasPrefix("csi ") && $0.key.hasSuffix(" u") }
            .filter { kind, _ in !enterKinds.contains { $0.1 == kind } }
            .values.reduce(0, +)
        parts.append("other kitty-encoded keys (CSI … u): \(otherKitty)")
        return parts.joined(separator: "; ") + "."
    }

    /// The parameter texts of `kind` with their counts: `"csi > u 1"` → `["1 ×2"]`; the kind without parameters
    /// reads `default`.
    private static func parameterCounts(_ output: [String: Int], kind: String) -> [String] {
        output.keys.sorted().compactMap { key in
            if key == kind {
                return "default ×\(output[key] ?? 0)"
            }
            guard key.hasPrefix(kind + " ") else {
                return nil
            }
            return "\(key.dropFirst(kind.count + 1)) ×\(output[key] ?? 0)"
        }
    }

    private static func total(_ output: [String: Int], kind: String) -> Int {
        output.filter { $0.key == kind || $0.key.hasPrefix(kind + " ") }.values.reduce(0, +)
    }

    private static func list(_ items: [String]) -> String {
        items.joined(separator: ", ")
    }
}
