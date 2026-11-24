import Foundation

/// The output of a fake program that redraws like Claude Code (brief SEL1). Read from the local Claude Code 2.1.311
/// binary (strings only, nothing run): the classic renderer redraws its live region in place (erase the previous
/// frame's
/// lines, cursor up, rewrite every line, line feeds between them) for each spinner tick; the fullscreen renderer
/// switches to the alternate screen (1049) and turns on mouse tracking "full" = 1000 + 1002 + 1003 + 1006 (`rG()`,
/// `dDn("full")`), and frames are wrapped in synchronized output (2026) when the terminal answers its probe.
enum ClaudeLikeOutput {
    /// Static transcript lines above the live region.
    static let transcript = ["alpha beta gamma", "second line of output"]
    /// The live region below the transcript: spinner, input box, status line.
    static func liveRegion(tick: Int) -> [String] {
        let spinner = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴"]
        return ["\(spinner[tick % spinner.count]) Working… (\(tick)s)", "> ask anything", "status: main"]
    }

    static let mouseTrackingOn = "\u{1B}[?1000h\u{1B}[?1002h\u{1B}[?1003h\u{1B}[?1006h"
    static let alternateScreenOn = "\u{1B}[?1049h"

    /// The first frame: the transcript, then the live region (no line feed after its last line, as Ink).
    static func firstFrame() -> String {
        transcript.map { $0 + "\r\n" }.joined() + liveRegion(tick: 0).joined(separator: "\r\n")
    }

    /// A classic redraw of the live region: erase each of its lines going up, then write the new frame.
    static func redraw(tick: Int) -> String {
        let lines = liveRegion(tick: tick)
        let erase = String(repeating: "\u{1B}[2K\u{1B}[1A", count: lines.count - 1) + "\u{1B}[2K\u{1B}[G"
        return erase + lines.joined(separator: "\r\n")
    }

    /// A fullscreen frame on the alternate screen: home, every row rewritten with line feeds, in a synchronized update.
    static func fullscreenFrame(tick: Int) -> String {
        let rows = transcript + liveRegion(tick: tick)
        return "\u{1B}[?2026h\u{1B}[H" + rows.map { $0 + "\u{1B}[K" }.joined(separator: "\r\n") + "\u{1B}[?2026l"
    }
}
