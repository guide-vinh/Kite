import CoreKit
import EditorKit
import Foundation

/// A file read for the Find in Files preview: its lines and the tokenizer of its language (`nil` above the editable
/// size, where the editor shows no colours either). The preview keeps the last one, so moving over the matches of one
/// file reads it once.
struct FindPreviewSource: Sendable {
    let relativePath: String
    let lines: [String]
    let tokenizer: (any SyntaxTokenizer)?

    /// The source of a loaded file: language detected as the editor does (file name, then the first line).
    init(relativePath: String, snapshot: TextDocumentSnapshot) {
        self.relativePath = relativePath
        lines = FindPreviewExcerpt.lines(of: snapshot.text)
        let name = (relativePath as NSString).lastPathComponent
        let firstLine = snapshot.text.prefix(Limits.editorFirstLineScanLength).prefix { $0 != "\n" }
        let language = SyntaxLanguage.detect(fileName: name, firstLine: String(firstLine))
        tokenizer = snapshot.readOnlyReason == .tooLargeToEdit ? nil : language.tokenizer
    }

    /// The source of `snapshot`, built off the main actor (splitting a large file takes a moment).
    @concurrent
    static func make(relativePath: String, snapshot: TextDocumentSnapshot) async -> FindPreviewSource {
        FindPreviewSource(relativePath: relativePath, snapshot: snapshot)
    }

    /// `true` while line `match.line` still reads as the search found it (the cached copy is not stale for it).
    func isCurrent(for match: ContentSearchMatch) -> Bool {
        relativePath == match.relativePath && lines.indices.contains(match.line - 1)
            && lines[match.line - 1] == match.lineText
    }

    /// The excerpt around `match`, computed off the main actor (lexing runs from the file's start).
    @concurrent
    func excerpt(around match: ContentSearchMatch, context: Int) async -> FindPreviewExcerpt? {
        FindPreviewExcerpt.make(lines: lines, match: match, context: context, tokenizer: tokenizer)
    }
}
