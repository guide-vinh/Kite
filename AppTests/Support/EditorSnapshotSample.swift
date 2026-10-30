/// A fixed Swift source for the opt-in editor renders (`ed-*`, `et-*`): the renders never change with the repository's
/// own files. Served by the fake text file service; it is never compiled.
enum EditorSnapshotSample {
    /// The line the renders put the caret on (current-line band).
    static let caretLine = 14

    static let swiftSource = """
    import Foundation
    import Observation

    /// Counts the words of a document and remembers the longest one.
    @MainActor
    @Observable
    final class WordCounter {
        /// The words counted so far.
        private(set) var count = 0
        /// The longest word seen; empty before the first one.
        private(set) var longest = ""

        func add(_ text: String) {
            for word in text.split(whereSeparator: \\.isWhitespace) {
                count += 1
                if word.count > longest.count {
                    longest = String(word)
                }
            }
        }

        /// Starts again from zero.
        func reset() {
            count = 0
            longest = ""
        }
    }

    enum Sample {
        static let greeting = "Hello, Kite!"
        static let limit = 42
        static let ratio = 0.75
    }

    """
}
