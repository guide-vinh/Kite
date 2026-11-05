import Foundation

/// The style part of `TerminalScreenSnapshot`: runs of equal non-default style in a line, as
/// `c<a>-<b> <attrs>; c<c>-<d> <attrs>` (1-based inclusive columns). Attributes in the order `fg=` `bg=`
/// `ul=<single|double|curly|dotted|dashed>` `ul-color=`, then `bold dim italic blink inverse hidden strike overline`;
/// colours as `idx(<n>)` or `#rrggbb` (lower-case hex).
enum StyleSnapshotText {
    private static let hexRadix = 16
    private static let hexDigitsPerChannel = 2
    private static let flagNames: [(TerminalStyleAttributes, String)] = [
        (.bold, "bold"), (.dim, "dim"), (.italic, "italic"), (.blink, "blink"), (.inverse, "inverse"),
        (.hidden, "hidden"), (.strikethrough, "strike"), (.overline, "overline"),
    ]

    /// The runs of `columns` cells whose style is `style(column)`, or `nil` when every cell has the default style.
    static func runs(columns: Int, style: (Int) -> TerminalStyle) -> String? {
        var runs: [String] = []
        var column = 0
        while column < columns {
            let runStyle = style(column)
            var end = column + 1
            while end < columns, style(end) == runStyle {
                end += 1
            }
            if runStyle != .default {
                runs.append("c\(column + 1)-\(end) " + attributes(runStyle))
            }
            column = end
        }
        return runs.isEmpty ? nil : runs.joined(separator: "; ")
    }

    static func attributes(_ style: TerminalStyle) -> String {
        var parts: [String] = []
        if style.foreground != .default {
            parts.append("fg=" + color(style.foreground))
        }
        if style.background != .default {
            parts.append("bg=" + color(style.background))
        }
        if style.underline != .none {
            parts.append("ul=" + underlineName(style.underline))
        }
        if style.underlineColor != .default {
            parts.append("ul-color=" + color(style.underlineColor))
        }
        for (flag, name) in flagNames where style.attributes.contains(flag) {
            parts.append(name)
        }
        return parts.joined(separator: " ")
    }

    private static func color(_ color: TerminalColor) -> String {
        switch color {
        case .default:
            "default"
        case let .indexed(index):
            "idx(\(index))"
        case let .rgb(red, green, blue):
            "#" + hex(red) + hex(green) + hex(blue)
        }
    }

    private static func hex(_ channel: UInt8) -> String {
        let digits = String(channel, radix: hexRadix)
        return String(repeating: "0", count: hexDigitsPerChannel - digits.count) + digits
    }

    private static func underlineName(_ style: TerminalUnderlineStyle) -> String {
        switch style {
        case .none: "none"
        case .single: "single"
        case .double: "double"
        case .curly: "curly"
        case .dotted: "dotted"
        case .dashed: "dashed"
        }
    }
}
