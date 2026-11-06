/// The dedicated sections of the sequence extraction (brief T16 B3), each a filter over `SequenceInventory` kinds.
struct SequenceExtractionSections: Sendable {
    let title: String
    /// The kinds of this section: equal to a prefix, or a prefix followed by a space and parameters.
    let prefixes: [String]

    func contains(_ kind: String) -> Bool {
        prefixes.contains { kind == $0 || kind.hasPrefix($0 + " ") }
    }

    /// The modes named in the "paste, focus, synchronized output, mouse" section.
    static let namedModes = [2004, 1004, 2026, 1000, 1002, 1003, 1006]

    static let all = [
        SequenceExtractionSections(
            title: "Kitty keyboard (CSI > u push, CSI < u pop, CSI = u set, CSI ? u query)",
            prefixes: ["csi > u", "csi < u", "csi = u", "csi ? u"]
        ),
        SequenceExtractionSections(
            title: "modifyOtherKeys and key modes (CSI > m/n, DECCKM, DECKPAM/DECKPNM)",
            prefixes: ["csi > m", "csi > n", "csi ? h 1", "csi ? l 1", "esc =", "esc >"]
        ),
        SequenceExtractionSections(
            title: "Bracketed paste, focus, synchronized output, mouse",
            prefixes: namedModes.flatMap { ["csi ? h \($0)", "csi ? l \($0)"] }
        ),
        SequenceExtractionSections(title: "DEC private modes set and reset", prefixes: ["csi ? h", "csi ? l"]),
        SequenceExtractionSections(title: "OSC numbers", prefixes: ["osc"]),
        SequenceExtractionSections(title: "DCS kinds", prefixes: ["dcs"]),
        SequenceExtractionSections(title: "DECRQM probes", prefixes: ["csi $ p", "csi ? $ p"]),
        SequenceExtractionSections(
            title: "Device attribute and version queries (DA1, DA2, DA3, XTVERSION)",
            prefixes: ["csi c", "csi > c", "csi = c", "csi > q"]
        ),
    ]
}
