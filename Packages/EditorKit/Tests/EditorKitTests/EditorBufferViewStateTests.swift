import AppKit
@testable import EditorKit
import Testing

/// REOPENTAB: a buffer's place read while an editor shows it, and a place given to a buffer, shown at once by the
/// editor showing it or by the next one.
@MainActor
struct EditorBufferViewStateTests {
    private static let longText = (1 ... 400).map { "line \($0)" }.joined(separator: "\n")

    @Test func aShownBufferReportsTheEditorsLivePlace() {
        let harness = EditorHarness(text: Self.longText)
        defer { harness.close() }
        #expect(harness.buffer.viewState == nil, "nothing stored while the editor still shows it")
        harness.textView.setSelectedRange(NSRange(location: 42, length: 3))
        #expect(harness.buffer.shownViewState?.selectedRanges == [NSRange(location: 42, length: 3)])
    }

    @Test func aBufferNeverShownHasNoPlace() {
        #expect(EditorBuffer(text: "abc").shownViewState == nil)
    }

    @Test func aRequestedPlaceShowsAtOnceInTheShowingEditor() {
        let harness = EditorHarness(text: Self.longText)
        defer { harness.close() }
        let state = EditorViewState(selectedRanges: [NSRange(location: 250, length: 0)], scrollOrigin: .zero)
        harness.buffer.requestViewState(state)
        #expect(harness.textView.selectedRange() == NSRange(location: 250, length: 0))
    }

    @Test func aRequestedPlaceWaitsForTheNextEditor() {
        let buffer = EditorBuffer(text: Self.longText)
        let state = EditorViewState(selectedRanges: [NSRange(location: 300, length: 4)], scrollOrigin: .zero)
        buffer.requestViewState(state)
        let controller = EditorController(buffer: buffer, configuration: TestPalette.configuration())
        defer { controller.detach() }
        #expect(controller.textView.selectedRange() == NSRange(location: 300, length: 4))
    }
}
