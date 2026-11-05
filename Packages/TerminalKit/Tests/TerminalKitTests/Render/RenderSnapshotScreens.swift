import Foundation
@testable import TerminalKit

/// The output of the generated snapshot samples (`t8-box`, `t8-styles`, `t8-cursor`).
enum RenderSnapshotScreens {
    private static let csi = "\u{1B}["
    private static let reset = "\u{1B}[0m"
    private static let newline = "\r\n"

    // MARK: Box drawing

    static let boxColumns = 52
    static let boxRows = 24
    /// Characters per row of the U+2500–U+259F chart.
    private static let chartWidth = 16

    /// The chart of all 160 characters (each row once joined, once spaced out), a Claude-Code-style input box,
    /// htop-like meters and three tables in light, double and heavy lines.
    static var box: String {
        let scalars = TerminalBoxDrawingTests.allScalars.map { String(Character($0)) }
        var lines = stride(from: 0, to: scalars.count, by: chartWidth).map { start in
            let row = scalars[start ..< min(start + chartWidth, scalars.count)]
            return row.joined() + "  " + row.joined(separator: " ")
        }
        lines += [
            "",
            "╭──────────────────────────────────────╮",
            "│ > Try \"fix the failing build\"        │",
            "╰──────────────────────────────────────╯",
            "  CPU [\(csi)32m|||||\(reset)░░░] 62%   MEM [████▓▒░   ]",
            "",
            "┌────┬────┐ ╔════╦════╗ ┏━━━━┳━━━━┓ ┄┄┄┄ ┅┅┅┅",
            "│ a  │ b  │ ║ a  ║ b  ║ ┃ a  ┃ b  ┃ ╌╌╌╌ ╍╍╍╍",
            "├────┼────┤ ╠════╬════╣ ┣━━━━╋━━━━┫ ┈┈┈┈ ┉┉┉┉",
            "│ c  │ d  │ ║ c  ║ d  ║ ┃ c  ┃ d  ┃ ╱╲╱╲ ╳╳╳╳",
            "└────┴────┘ ╚════╩════╝ ┗━━━━┻━━━━┛ ▁▂▃▄▅▆▇█",
            "╒══╤══╕ ╓──╥──╖ ┍━━┯━━┑ ┎──┰──┒ ╭─╮╭─╮",
            "╞══╪══╡ ╟──╫──╢ ┝━━┿━━┥ ┠──╂──┨ ╰─╯╰─╯",
            "╘══╧══╛ ╙──╨──╜ ┕━━┷━━┙ ┖──┸──┚ ▖▗▘▙▚▛▜▝▞▟",
        ]
        return lines.joined(separator: newline)
    }

    // MARK: Styles

    static let stylesColumns = 48
    static let stylesRows = 13
    /// Columns of the 256-colour strip and the truecolor gradient.
    private static let stripWidth = 48
    private static let firstExtendedColour = 16
    private static let colourCount = 256
    private static let channelMax = 255

    static var styles: String {
        let ansi = (0 ..< 8).map { "\(csi)4\($0)m  \(reset)\(csi)3\($0)mAa\(reset) " }.joined()
        let bright = (0 ..< 8).map { "\(csi)10\($0)m  \(reset)\(csi)9\($0)mAa\(reset) " }.joined()
        let strip = (firstExtendedColour ..< colourCount).map { "\(csi)48;5;\($0)m " }
        let stripRows = stride(from: 0, to: strip.count, by: stripWidth).map {
            strip[$0 ..< min($0 + stripWidth, strip.count)].joined() + reset
        }
        let gradient = (0 ..< stripWidth).map { column in
            let red = column * channelMax / (stripWidth - 1)
            return "\(csi)48;2;\(red);\(channelMax - red);160m "
        }.joined() + reset
        return ([
            "\(csi)1mbold\(reset) \(csi)3mitalic\(reset) \(csi)1;3mbold italic\(reset) \(csi)2mdim\(reset) "
                + "\(csi)5mblink\(reset)",
            "\(csi)4:1msingle\(reset) \(csi)4:2mdouble\(reset) \(csi)4:3mcurly\(reset) \(csi)4:4mdotted\(reset) "
                + "\(csi)4:5mdashed\(reset)",
            "\(csi)4:3;58;5;196mcurly in SGR 58 red\(reset) \(csi)4:2;58;2;0;160;255mdouble truecolor\(reset)",
            "\(csi)9mstrike\(reset) \(csi)53moverline\(reset) \(csi)7minverse\(reset) [\(csi)8mhidden\(reset)] "
                + "\(csi)2;7mdim inverse\(reset)",
            "Tiếng Việt: \(csi)1mẪ Ổ\(reset) \(csi)3mỞ Ệ\(reset) \(csi)1;3mỰ ằ\(reset) ✻ ⎿ 中文",
            ansi,
            bright,
        ] + stripRows + [gradient]).joined(separator: newline)
    }

    // MARK: Cursor

    static let cursorColumns = 16
    /// Column of the cursor in each cursor row.
    static let cursorColumn = 11
    /// Each sample's label, DECSCUSR parameter and whether it is drawn hollow (window not key).
    static let cursorRows: [(label: String, decscusr: Int, isHollow: Bool)] = [
        ("block", RenderTestSupport.steadyBlock, false), ("bar", RenderTestSupport.blinkingBar, false),
        ("underline", RenderTestSupport.steadyUnderline, false), ("hollow", RenderTestSupport.steadyBlock, true),
    ]

    static var cursor: String {
        cursorRows.map { row in
            row.label.padding(toLength: cursorColumn, withPad: " ", startingAt: 0) + "x"
        }.joined(separator: newline + newline)
    }

    /// Screen row of cursor sample `index` (a blank row between samples keeps their cursors apart).
    static func cursorRow(_ index: Int) -> Int {
        2 * index
    }

    static var cursorScreenRows: Int {
        cursorRow(cursorRows.count - 1) + 1
    }
}
