@testable import EditorKit
import Foundation
import Testing

/// The parser stays linear: a document at the preview's size limit (512 KiB, `Limits.maxMarkdownPreviewSize` in the
/// app) of mixed blocks, and hostile shapes (deep nesting, a huge paragraph, many table-like lines), each parse well
/// under `budget` in a Debug build.
struct MarkdownParserPerformanceTests {
    /// Generous for a Debug build on any Apple Silicon Mac; a quadratic parser takes minutes on these inputs.
    static let budget: Duration = .seconds(3)
    static let targetSize = 512 * 1024

    private static let section = """
    ## Section %d

    Some *text* with `code`, **strong** words and a [link](docs/page-%d.md).
    A second line of the same paragraph.

    - item one
      - nested item
    - [x] done task
    1. first
    2. second

    > quoted text
    > more quote

    | Column | Value |
    | --- | ---: |
    | a | %d |

    ```swift
    let value = %d
    ```

    ---

    """

    private static func repeated(_ text: String, toSize size: Int) -> String {
        var result = ""
        var index = 0
        while result.utf8.count < size {
            result += text.replacingOccurrences(of: "%d", with: String(index))
            index += 1
        }
        return result
    }

    private static func measure(_ text: String) -> (Duration, Int) {
        var count = 0
        let duration = ContinuousClock().measure {
            count = MarkdownBlockParser.parse(text).count
        }
        return (duration, count)
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func aMixedDocumentAtTheSizeLimit() {
        let text = Self.repeated(Self.section, toSize: Self.targetSize)
        let (duration, count) = Self.measure(text)
        #expect(count > 1000)
        #expect(duration < Self.budget, "\(duration)")
    }

    @Test(.tags(.timingBudget), .runsTimingBudget) func hostileShapes() {
        let shapes = [
            Self.repeated("- a\n  - b\n    - c\n      - d\n        - e\n", toSize: Self.targetSize),
            Self.repeated(">>>>>>>>>>>>>>>>>>>>>>>>>>>>>> deep\n", toSize: Self.targetSize),
            Self.repeated("word ", toSize: Self.targetSize),
            Self.repeated("a | b | c\n", toSize: Self.targetSize),
            Self.repeated("![x](", toSize: Self.targetSize),
            Self.repeated("```\n", toSize: Self.targetSize),
        ]
        for text in shapes {
            let (duration, _) = Self.measure(text)
            #expect(duration < Self.budget, "\(duration) for \(text.prefix(12))")
        }
    }
}
