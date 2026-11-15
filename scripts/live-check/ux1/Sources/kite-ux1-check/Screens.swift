import CoreGraphics
import Foundation
import UX1CheckCore

/// On-screen windows and window-only screenshots of the copy.
@MainActor
final class Screens {
    private let evidence: URL
    private(set) var refused: String?

    init(evidence: URL) {
        self.evidence = evidence
    }

    /// Front to back.
    nonisolated static func windows() -> [ScreenWindow] {
        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]) ?? []
        return list.compactMap { info in
            guard let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsInfo) else { return nil }
            return ScreenWindow(
                ownerPID: pid, layer: info[kCGWindowLayer as String] as? Int ?? 0, bounds: bounds,
                alpha: info[kCGWindowAlpha as String] as? Double ?? 1
            )
        }
    }

    /// The copy's on-screen window numbers (child panels included).
    static func windowNumbers(pid: Int32) -> [Int] {
        let list = (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]]) ?? []
        return list.compactMap { info in
            (info[kCGWindowOwnerPID as String] as? Int32) == pid ? info[kCGWindowNumber as String] as? Int : nil
        }
    }

    /// `screencapture -l` of each of the copy's windows. After the first refusal (no Screen Recording permission)
    /// no more attempts are made, so the system prompt is not raised again; the run carries on.
    func shoot(_ name: String, pid: Int32) -> [String] {
        guard refused == nil else { return [] }
        var files: [String] = []
        for (offset, number) in Self.windowNumbers(pid: pid).enumerated() {
            let file = evidence.appendingPathComponent("\(name)-w\(offset).png")
            let result = Shell.run("/usr/sbin/screencapture", ["-x", "-o", "-l", "\(number)", file.path])
            let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
            // try? above: a missing file is the refusal case itself, handled next.
            guard result.status == 0, size > 0 else {
                refused = "screencapture -l refused (exit \(result.status)): needs Screen Recording permission for "
                    + "the process running the tool; no screenshots after \(name)"
                return files
            }
            files.append(file.lastPathComponent)
        }
        return files
    }
}
