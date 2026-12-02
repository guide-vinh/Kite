/// Finds inline code spans in one Markdown line (CHATVIEW links). Pure.
enum ChatMarkdownSpans {
    /// A line that opens or closes a fenced code block.
    static func isFence(_ line: String) -> Bool {
        let trimmed = line.drop { $0 == " " }
        return trimmed.hasPrefix("```") || trimmed.hasPrefix("~~~")
    }

    /// `line` with each single-backtick code span replaced by `replace(content)`, or kept when it returns nil. Spans
    /// already inside a link's text (`[`x`](…)`) and double-backtick spans are kept.
    static func replacingCodeSpans(in line: String, replace: (String) -> String?) -> String {
        var result = ""
        var index = line.startIndex
        while let open = line[index...].firstIndex(of: "`") {
            result += line[index ..< open]
            let afterOpen = line.index(after: open)
            guard afterOpen < line.endIndex, line[afterOpen] != "`",
                  let close = line[afterOpen...].firstIndex(of: "`")
            else {
                result += line[open...]
                return result
            }
            let content = String(line[afterOpen ..< close])
            let afterClose = line.index(after: close)
            let isLinkText = open > line.startIndex && line[line.index(before: open)] == "["
            if !isLinkText, let replacement = replace(content) {
                result += replacement
            } else {
                result += line[open ..< afterClose]
            }
            index = afterClose
        }
        result += line[index...]
        return result
    }
}
