import CoreGraphics
import Foundation
import LiveCheckCore

/// Evidence of the LC2 AI checks besides the runner's window screenshot: AX/state readout text files
/// (`EvidenceNaming.readoutName`, next to the screenshots) and crops of a copy window of any level (the menu bar
/// panel floats at the pop-up menu level, the status item at the status level, which `WindowLocator` leaves out),
/// found by the copy's PID and the element's AX frame and captured with `screencapture -l <window id>` only.
@MainActor
struct L2Evidence {
    let context: CheckContext

    /// Writes `lines` as the check's next readout file; returns its name, or why it could not be written.
    @discardableResult
    func readout(_ lines: [String]) -> String {
        let folder = context.evidence.folder
        var index = 1
        var url = folder.appendingPathComponent(EvidenceNaming.readoutName(
            checkID: context.currentCheckID,
            index: index
        ))
        while FileManager.default.fileExists(atPath: url.path) {
            index += 1
            url = folder.appendingPathComponent(EvidenceNaming.readoutName(
                checkID: context.currentCheckID,
                index: index
            ))
        }
        do {
            try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url)
            return url.lastPathComponent
        } catch {
            return "readout not written (\(error.localizedDescription))"
        }
    }

    /// A crop of the copy's on-screen window (any level) that holds `frame`'s centre, the smallest such one; the
    /// result names the file or says why there is none.
    func capture(windowHolding frame: CGRect?) async -> String {
        guard let frame, let window = Self.window(pid: context.pid, holding: CGPoint(x: frame.midX, y: frame.midY))
        else { return "no window of pid \(context.pid) at the element's frame" }
        let url = context.evidence.nextScreenshotURL(checkID: context.currentCheckID)
        do {
            let screencapture = try context.tools.tool("screencapture")
            _ = try await context.tools.shell.checked(screencapture, ["-l", String(window), "-o", "-x", url.path])
            return url.lastPathComponent
        } catch {
            return "crop failed: \(error.localizedDescription)"
        }
    }

    /// The window number of `pid`'s smallest on-screen window whose bounds hold `point` (top-left global coordinates).
    static func window(pid: pid_t, holding point: CGPoint) -> CGWindowID? {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let matches: [(CGWindowID, CGFloat)] = info.compactMap { entry in
            guard let owner = entry[kCGWindowOwnerPID as String] as? Int, owner == Int(pid),
                  let number = entry[kCGWindowNumber as String] as? Int,
                  let boundsInfo = entry[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo), bounds.contains(point)
            else { return nil }
            return (CGWindowID(number), bounds.width * bounds.height)
        }
        return matches.min { $0.1 < $1.1 }?.0
    }
}
