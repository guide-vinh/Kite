/// The attributes of one cell in the replay comparison's small common model (brief T16 B2). Underline is yes/no
/// (styles and colours of underlines are not compared); blink, hidden and overline are not compared.
struct ReplayCellStyle: Equatable, Sendable, CustomStringConvertible {
    var bold = false
    var dim = false
    var italic = false
    var underline = false
    var inverse = false
    var strikethrough = false
    var foreground = ReplayColor.default
    var background = ReplayColor.default

    static let plain = ReplayCellStyle()

    var description: String {
        let flags: [(Bool, String)] = [
            (bold, "bold"), (dim, "dim"), (italic, "italic"), (underline, "underline"), (inverse, "inverse"),
            (strikethrough, "strikethrough"),
        ]
        let names = flags.filter(\.0).map(\.1)
        return (names + ["fg \(foreground)", "bg \(background)"]).joined(separator: " ")
    }
}
