import ApplicationServices
import CoreGraphics
import Foundation
import LiveCheckCore

/// STATEFIX (2026-12-05): the steps that check UI state across a relaunch — what each editor pane's body shows, and
/// the focused window's frame on its screen.
///
///     expect-editor <text> | expect-no-editor <text>   (an editor text area of the copy shows / none shows `text`)
///     editortext <label>                               (each editor text area's text, to the readout)
///     expect-area <label> = <text> | expect-no-area <label> = <text>   (a text area with that label, e.g. the
///         commit message, shows / none shows `text`)
///     setframe <dx> <dy> <w> <h> | expect-frame <dx> <dy> <w> <h>
///         (the focused window's frame, from the top-left of its screen's visible frame, in points)
extension Audit3Steps {
    /// The verbs of this extension; `false` when `verb` is not one of them.
    func runState(_ verb: String, _ rest: String, verdict: inout EditorVerdict) async throws -> Bool {
        switch verb {
        case "expect-editor":
            verdict.expect(editorTexts().contains { $0.contains(rest) }, "an editor pane shows \"\(rest)\"")
        case "expect-no-editor":
            verdict.expect(!editorTexts().contains { $0.contains(rest) }, "no editor pane shows \"\(rest)\"")
        case "expect-area", "expect-no-area":
            let parts = rest.components(separatedBy: " = ")
            guard parts.count == 2 else { throw EditorCheckError.notFound("<label> = <text> (\(rest))") }
            let shows = areaTexts(label: parts[0]).contains { $0.contains(parts[1]) }
            let wanted = verb == "expect-area"
            verdict.expect(shows == wanted, "\(wanted ? "a" : "no") \"\(parts[0])\" shows \"\(parts[1])\"")
        case "editortext":
            var lines = ["# editor texts: \(rest)"]
            for (index, text) in editorTexts().enumerated() {
                lines.append("## editor \(index + 1)")
                lines += text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            }
            readoutLines(lines)
        case "setframe": try await setFrame(Self.frameArguments(rest))
        case "expect-frame":
            let wanted = try Self.frameArguments(rest)
            let frame = relativeFrame()
            let matches = frame.map { Self.close($0, wanted) } ?? false
            verdict.expect(matches, "window frame \(Self.describe(wanted)) (is: \(frame.map(Self.describe) ?? "?"))")
        default: return try await runAttention(verb, rest, verdict: &verdict)
        }
        return true
    }

    /// The text of every editor text area (role AXTextArea, label "Editor"), focused window first.
    func editorTexts() -> [String] {
        areaTexts(label: "Editor")
    }

    /// The text of every text area labelled `label`, focused window first.
    func areaTexts(label: String) -> [String] {
        orderedWindows.flatMap { window in
            AXSearch.all(AXQuery(role: kAXTextAreaRole), under: window).filter { $0.label == label }
        }
        .compactMap(\.valueText)
    }

    // MARK: Frame

    /// How far a restored frame may be from the wanted one (rounding to backing pixels).
    static let frameTolerance: CGFloat = 2

    private func setFrame(_ wanted: CGRect) async throws {
        guard let window = focusedWindow, let visible = visibleFrame(of: window) else {
            throw EditorCheckError.notFound("the focused window and its screen")
        }
        var size = wanted.size
        var origin = CGPoint(x: visible.minX + wanted.minX, y: visible.minY + wanted.minY)
        guard let sizeValue = AXValueCreate(.cgSize, &size), let originValue = AXValueCreate(.cgPoint, &origin) else {
            throw EditorCheckError.notFound("an AXSize or AXPosition value")
        }
        // Position first, then the size twice: a size set before the move was not kept (20261205-1714).
        try gate.setAttribute(kAXPositionAttribute, to: originValue, on: window)
        try await Waiter.pause(.milliseconds(300))
        for _ in 0 ..< 2 {
            try gate.setAttribute(kAXSizeAttribute, to: sizeValue, on: window)
            try await Waiter.pause(.milliseconds(300))
        }
        context.log("setframe: asked \(Self.describe(wanted)), is \(relativeFrame().map(Self.describe) ?? "?")")
    }

    /// The focused window's frame from the top-left of its screen's visible frame (Quartz, points).
    private func relativeFrame() -> CGRect? {
        guard let window = focusedWindow, let frame = EditorAX.frame(window), let visible = visibleFrame(of: window)
        else { return nil }
        return CGRect(
            x: frame.minX - visible.minX,
            y: frame.minY - visible.minY,
            width: frame.width,
            height: frame.height
        )
    }

    private func visibleFrame(of window: AXElement) -> CGRect? {
        guard let frame = EditorAX.frame(window), let found = ScreenReader.screen(holding: frame) else { return nil }
        return ScreenCoordinates.quartzVisibleFrame(of: found.screen, in: found.all)
    }

    static func frameArguments(_ rest: String) throws -> CGRect {
        let numbers = rest.split(separator: " ").compactMap { Double($0) }
        guard numbers.count == 4 else { throw EditorCheckError.notFound("4 numbers: dx dy w h (\(rest))") }
        return CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
    }

    static func close(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) <= frameTolerance && abs(lhs.minY - rhs.minY) <= frameTolerance
            && abs(lhs.width - rhs.width) <= frameTolerance && abs(lhs.height - rhs.height) <= frameTolerance
    }

    static func describe(_ rect: CGRect) -> String {
        "\(Int(rect.minX)),\(Int(rect.minY)) \(Int(rect.width))x\(Int(rect.height))"
    }
}
