import Foundation
@testable import Kite
import Testing

/// UX2-55: Go to Line says, while the typed line is past the end, that Return goes to the last line.
@MainActor
struct GoToLineHintTests {
    @Test func theHintFollowsTheTypedLine() {
        #expect(GoToLineHint(query: "", isInvalid: false, lineCount: 34) == .range)
        #expect(GoToLineHint(query: "34", isInvalid: false, lineCount: 34) == .range)
        #expect(GoToLineHint(query: "35", isInvalid: false, lineCount: 34) == .pastEnd(line: 35))
        #expect(GoToLineHint(query: "42:7", isInvalid: false, lineCount: 34) == .pastEnd(line: 42))
        #expect(GoToLineHint(query: "4a", isInvalid: false, lineCount: 34) == .range, "not a line yet: no warning")
        #expect(GoToLineHint(query: "4a", isInvalid: true, lineCount: 34) == .invalid)
        #expect(!GoToLineHint.range.isWarning)
        #expect(GoToLineHint.pastEnd(line: 2).isWarning)
        #expect(GoToLineHint.invalid.isWarning)
    }

    @Test func theViewModelShowsItWhileTypingAndReturnStillGoes() {
        let viewModel = GoToLineViewModel()
        let targets = CallRecorder<LineColumnQuery>()
        viewModel.onGoTo = { targets.record($0) }
        viewModel.present(lineCount: 34)
        viewModel.query = "42"
        #expect(viewModel.hint == .pastEnd(line: 42))
        viewModel.confirm()
        #expect(targets.values == [LineColumnQuery(line: 42, column: 1)], "the editor clamps to the last line")
    }

    @Test func pastEndTextReadsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(
            EditorText.goToLinePastEnd(
                line: 1300, lineCount: 1250, bundle: english, locale: Locale(identifier: "en_US")
            ) == "Line 1,300 is past the end. Return goes to the last line, 1,250."
        )
        #expect(
            EditorText.goToLinePastEnd(line: 42, lineCount: 34, bundle: vietnamese, locale: Locale(identifier: "vi_VN"))
                == "Dòng 42 vượt quá cuối tệp. Return sẽ đến dòng cuối, 34."
        )
    }
}
