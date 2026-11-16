import AppKit
@testable import TerminalKit
import Testing

/// Reproduction attempt for the user's symptom: `git push` typed with OpenKey Telex shows `git puâh` in Kite
/// (Terminal.app is fine). Drives the real session view in a window with OpenKey-shaped events, for every modelled
/// restore form × FixRecommendBrowser on/off × event builder × keyboard mode, and checks the exact pty bytes and the
/// screen after a ZLE-like echo.
@MainActor
@Suite(.mainActorHeavy)
struct OpenKeyPushReproductionTests {
    @Test(arguments: OpenKeyPushSequences.Restore.allCases, [false, true])
    func pushSequenceSendsExactBytesInEveryPlainTextMode(
        restore: OpenKeyPushSequences.Restore,
        fixBrowser: Bool
    ) throws {
        let steps = OpenKeyPushSequences.steps(restore: restore, fixBrowser: fixBrowser)
        let expected = steps.flatMap(\.expectedBytes)
        for mode in TerminalKeyboardMode.plainTextModes {
            for builder in KeyEventBuilder.allCases {
                let harness = try TerminalInputHarness(mode: mode)
                try harness.play(steps, builder: builder)
                #expect(
                    harness.bytes == expected,
                    "\(mode) \(builder): \(String(decoding: harness.bytes, as: UTF8.self).debugDescription)"
                )
                let result = harness.echoedScreenLine()
                #expect(
                    result.editor == OpenKeyPushSequences.expectedLine,
                    "\(mode) \(builder): \(result.editor.debugDescription)"
                )
                #expect(
                    result.screen + " " == OpenKeyPushSequences.expectedLine,
                    "\(mode) \(builder): \(result.screen.debugDescription)"
                )
            }
        }
    }

    @Test func harnessViewIsFirstResponderWithAnInputContext() throws {
        let harness = try TerminalInputHarness(mode: .legacy)
        let isFirstResponder = harness.window.firstResponder === harness.view
        #expect(isFirstResponder)
        #expect(harness.view.inputContext != nil)
    }
}
