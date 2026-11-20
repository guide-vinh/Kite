import CoreKit
import Foundation

/// Finds the targets a Makefile offers, by reading its text only (FR-RUN-01). Pure (`MakefileTargetParserTests`).
///
/// A rule line is not tab-indented and reads `name[ name…]:` or `name::`. Skipped: variable assignments (`=`, `:=`,
/// `::=`, `?=`, `+=`, `!=` before the colon or right after it), pattern rules (`%`), computed names (`$`), special
/// targets (leading `.`), `define … endef` blocks, recipe lines and directives. `\` continuations are joined first.
/// `include` is not followed: only targets written in this file are listed. Duplicates collapse to the first one.
/// A `## text` comment on the rule line is the target's description.
public enum MakefileTargetParser {
    /// The manifest names make reads, in make's own order; the first one present is used.
    public static let fileNames = ["GNUmakefile", "makefile", "Makefile"]

    private static let makeWord = "make"
    private static let continuation: Character = "\\"
    private static let comment: Character = "#"
    private static let descriptionMarker = "##"
    private static let recipePrefix: Character = "\t"
    private static let defineWord = "define"
    private static let endefWord = "endef"
    private static let directives: Set<String> = [
        "include", "-include", "sinclude", "ifeq", "ifneq", "ifdef", "ifndef", "else", "endif", "export",
        "unexport", "override", "private", "vpath", "undefine", "load", "-load",
    ]
    private static let nameStart = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_")
    private static let nameRest = nameStart.union("./+-")

    /// The Makefile's tasks in file order, and how many target names were skipped because they cannot be typed
    /// (unicode, quotes, ...). The names themselves are never returned for logging.
    public static func tasks(in text: String) -> (tasks: [ProjectTask], skippedNames: Int) {
        var order: [String] = []
        var details: [String: String] = [:]
        var skipped = 0
        var defineDepth = 0
        for line in logicalLines(of: text) {
            if updateDefineDepth(&defineDepth, line: line) {
                continue
            }
            guard let rule = rule(in: line) else { continue }
            for name in rule.names.map(String.init) {
                guard isTypeable(name) else {
                    skipped += 1
                    continue
                }
                if !details.keys.contains(name) {
                    order.append(name)
                    details[name] = rule.detail ?? ""
                } else if details[name] == "", let detail = rule.detail {
                    details[name] = detail
                }
            }
        }
        let tasks = order.compactMap { name -> ProjectTask? in
            guard let word = ShellWord.quoted(name) else { return nil }
            let detail = details[name].flatMap { $0.isEmpty ? nil : $0 }
            return ProjectTask(kind: .make, name: name, detail: detail, commandLine: makeWord + " " + word)
        }
        return (tasks, skipped + order.count - tasks.count)
    }

    /// Physical lines with `\` continuations joined (make replaces backslash-newline by one space).
    static func logicalLines(of text: String) -> [String] {
        var lines: [String] = []
        var pending: String?
        // `\r\n` is one Character, so CRLF files split like LF ones.
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            let continues = line.last == continuation
            let piece = continues ? String(line.dropLast()) : String(line)
            let joined = pending.map { $0 + " " + String(piece.drop { $0 == " " || $0 == "\t" }) } ?? piece
            if continues {
                pending = joined
            } else {
                lines.append(joined)
                pending = nil
            }
        }
        if let pending {
            lines.append(pending)
        }
        return lines
    }

    /// Tracks `define … endef` nesting; `true` when `line` is inside a block or opens / closes one.
    private static func updateDefineDepth(_ depth: inout Int, line: String) -> Bool {
        let words = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
        let first = words.first.map(String.init)
        let opensBlock = first == defineWord
            || (words.count > 1 && ["export", "override", "private"].contains(first) && words[1] == defineWord)
        if opensBlock {
            depth += 1
            return true
        }
        if depth > 0 {
            if first == endefWord {
                depth -= 1
            }
            return true
        }
        return false
    }

    /// The target names and description of a rule line, or `nil` when the line is no rule Kite lists.
    private static func rule(in line: String) -> (names: [Substring], detail: String?)? {
        guard line.first != recipePrefix else { return nil }
        let commentStart = line.firstIndex(of: comment)
        let code = line[..<(commentStart ?? line.endIndex)]
        guard let colon = code.firstIndex(of: ":") else { return nil }
        let head = code[..<colon]
        let afterColon = code[code.index(after: colon)...]
        guard !head.contains("="), !isAssignment(afterColon), !head.contains("%"), !head.contains("$") else {
            return nil
        }
        let names = head.split(whereSeparator: { $0 == " " || $0 == "\t" })
        guard let first = names.first, names.count == 1 || !directives.contains(String(first)) else { return nil }
        let detail = commentStart.flatMap { description(in: line[$0...]) }
        // `name\ with\ space:` is one escaped name, which cannot be typed: hand it back whole so it is skipped.
        if head.contains(continuation) {
            return ([Substring(head.trimmingCharacters(in: .whitespaces))], detail)
        }
        let visible = names.filter { $0.first != "." }
        guard !visible.isEmpty else { return nil }
        return (visible, detail)
    }

    /// Whether the text right after the first colon makes the line an assignment (`:=`, `::=`, `:::=`).
    private static func isAssignment(_ afterColon: Substring) -> Bool {
        afterColon.drop { $0 == ":" }.first == "="
    }

    /// The text of a `## text` comment, trimmed; `nil` for a plain `#` comment or an empty description.
    private static func description(in comment: Substring) -> String? {
        guard comment.hasPrefix(descriptionMarker) else { return nil }
        let text = comment.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : text
    }

    private static func isTypeable(_ name: String) -> Bool {
        guard let first = name.first, nameStart.contains(first) else { return false }
        return name.dropFirst().allSatisfy(nameRest.contains)
    }
}
