import Foundation

/// Detects whether a document indents with tabs or spaces.
enum IndentationDetector {
    private static let tab = unichar(0x09)
    private static let space = unichar(0x20)

    /// `true` when more of the first `sampleLines` indented lines start with a tab than with a space.
    /// A document without indented lines uses spaces.
    static func usesTabs(in text: NSString, sampleLines: Int = EditorLimits.indentationSampleLines) -> Bool {
        var tabLines = 0
        var spaceLines = 0
        var offset = 0
        var linesSeen = 0
        while offset < text.length, linesSeen < sampleLines {
            switch text.character(at: offset) {
            case tab: tabLines += 1
            case space: spaceLines += 1
            default: break
            }
            linesSeen += 1
            let rest = NSRange(location: offset, length: text.length - offset)
            let lineFeed = text.range(of: "\n", options: .literal, range: rest)
            guard lineFeed.location != NSNotFound else {
                break
            }
            offset = NSMaxRange(lineFeed)
        }
        return tabLines > spaceLines
    }
}
