/// Reads a paragraph that consists only of images: `![alt](source)`, `![alt](<source with spaces> "title")`, several
/// separated by whitespace (a row of badges). Anything else in the paragraph (text, a link around an image) makes it
/// an ordinary paragraph.
enum MarkdownImageScanner {
    /// The images of `paragraph`, or `nil` when it holds anything besides images.
    static func images(in paragraph: String) -> [MarkdownImage]? {
        var rest = paragraph.trimmingWhitespace()
        var images: [MarkdownImage] = []
        while !rest.isEmpty {
            guard let (image, after) = image(at: rest) else {
                return nil
            }
            images.append(image)
            rest = after.drop { $0.isWhitespace }
        }
        return images.isEmpty ? nil : images
    }

    /// The image starting at `text`, and the text after it.
    private static func image(at text: Substring) -> (MarkdownImage, Substring)? {
        guard text.hasPrefix("!["), let altEnd = closingBracket(in: text.dropFirst(2)) else {
            return nil
        }
        let alt = text[text.index(text.startIndex, offsetBy: 2) ..< altEnd]
        let afterAlt = text[text.index(after: altEnd)...]
        guard afterAlt.first == "(", let close = afterAlt.firstIndex(of: ")") else {
            return nil
        }
        let inside = afterAlt[afterAlt.index(after: afterAlt.startIndex) ..< close].trimmingWhitespace()
        guard let (source, title) = destination(inside) else {
            return nil
        }
        return (
            MarkdownImage(alt: String(alt), source: source, title: title),
            afterAlt[afterAlt.index(after: close)...]
        )
    }

    /// The `]` closing the alt text (nested brackets balanced, `\]` skipped).
    private static func closingBracket(in text: Substring) -> String.Index? {
        var depth = 0
        var index = text.startIndex
        while index < text.endIndex {
            switch text[index] {
            case "\\":
                index = text.index(after: index)
                if index == text.endIndex {
                    return nil
                }
            case "[": depth += 1
            case "]":
                if depth == 0 {
                    return index
                }
                depth -= 1
            default: break
            }
            index = text.index(after: index)
        }
        return nil
    }

    /// The destination (`<…>` or up to the first space) and the optional quoted title.
    private static func destination(_ inside: Substring) -> (String, String?)? {
        var source: Substring
        let rest: Substring
        if inside.first == "<", let end = inside.firstIndex(of: ">") {
            source = inside[inside.index(after: inside.startIndex) ..< end]
            rest = inside[inside.index(after: end)...]
        } else {
            source = inside.prefix { !$0.isWhitespace }
            rest = inside.dropFirst(source.count)
        }
        let titleText = rest.trimmingWhitespace()
        guard !source.isEmpty else {
            return nil
        }
        guard !titleText.isEmpty else {
            return (String(source), nil)
        }
        guard let open = titleText.first, let close = titleText.last, titleText.count >= 2,
              (open == "\"" && close == "\"") || (open == "'" && close == "'")
        else {
            return nil
        }
        source = source.trimmingWhitespace()
        return (String(source), String(titleText.dropFirst().dropLast()))
    }
}
