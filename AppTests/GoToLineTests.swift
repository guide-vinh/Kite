import Foundation
@testable import Kite
import Testing

/// Go to Line: the field's parser (`LineColumnQuery`), the card's view model and its range text in both languages.
@MainActor
struct GoToLineTests {
    @Test func parsesLineAndLineColumn() {
        #expect(LineColumnQuery("42") == LineColumnQuery(line: 42, column: 1))
        #expect(LineColumnQuery(" 7:12 ") == LineColumnQuery(line: 7, column: 12))
        #expect(LineColumnQuery("99999999") == LineColumnQuery(line: 99_999_999, column: 1), "the editor clamps")
    }

    @Test(arguments: ["", " ", "0", "-3", "+3", "a", "3:", ":4", "3:0", "1:2:3", "4 2", "٣", "1.5"])
    func rejectsAnythingElse(text: String) {
        #expect(LineColumnQuery(text) == nil, "\(text)")
    }

    @Test func confirmGoesToTheTargetAndCloses() {
        let viewModel = GoToLineViewModel()
        let targets = CallRecorder<LineColumnQuery>()
        let cancels = CallRecorder<Bool>()
        viewModel.onGoTo = { targets.record($0) }
        viewModel.onCancel = { cancels.record(true) }
        viewModel.present(lineCount: 120)
        #expect(viewModel.isPresented)
        #expect(viewModel.lineCount == 120)
        viewModel.query = "12:3"
        viewModel.confirm()
        #expect(targets.values == [LineColumnQuery(line: 12, column: 3)])
        #expect(!viewModel.isPresented)
        #expect(cancels.count == 0)
    }

    @Test func invalidTextKeepsTheCardWithAHintUntilEdited() {
        let viewModel = GoToLineViewModel()
        viewModel.onGoTo = { _ in Issue.record("no target for invalid text") }
        viewModel.present(lineCount: 0)
        #expect(viewModel.lineCount == 1, "an empty file has one line")
        viewModel.query = "abc"
        viewModel.confirm()
        #expect(viewModel.isPresented)
        #expect(viewModel.isInvalid)
        viewModel.query = "ab"
        #expect(!viewModel.isInvalid)
    }

    @Test func dismissCancelsOnce() {
        let viewModel = GoToLineViewModel()
        let cancels = CallRecorder<Bool>()
        viewModel.onCancel = { cancels.record(true) }
        viewModel.dismiss()
        #expect(cancels.count == 0, "not shown")
        viewModel.present(lineCount: 3)
        viewModel.dismiss()
        viewModel.dismiss()
        #expect(cancels.count == 1)
        #expect(!viewModel.isPresented)
    }

    @Test func rangeTextReadsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(EditorText.goToLineRange(lineCount: 1250, bundle: english, locale: Locale(identifier: "en_US"))
            == "Lines 1 to 1,250")
        #expect(EditorText.goToLineRange(lineCount: 3, bundle: vietnamese, locale: Locale(identifier: "vi_VN"))
            == "Dòng 1 đến 3")
    }
}
