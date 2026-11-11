/// GitHub-style heading anchors: lower case, letters, digits, `-` and `_` kept, spaces become `-`, everything else
/// dropped; a repeated slug gets `-1`, `-2`… in document order. So `[Install](#install)` finds "## Install".
struct MarkdownHeadingSlugger {
    private var used: [String: Int] = [:]

    /// The slug of `text` alone (no duplicate suffix).
    static func slug(_ text: String) -> String {
        var slug = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber || character == "-" || character == "_" {
                slug.append(character)
            } else if character == " " {
                slug.append("-")
            }
        }
        return slug
    }

    /// The unique anchor for the next heading reading `text`.
    mutating func anchor(for text: String) -> String {
        let base = Self.slug(text)
        guard let count = used[base] else {
            used[base] = 0
            return base
        }
        var next = count + 1
        while used["\(base)-\(next)"] != nil {
            next += 1
        }
        used[base] = next
        used["\(base)-\(next)"] = 0
        return "\(base)-\(next)"
    }
}
