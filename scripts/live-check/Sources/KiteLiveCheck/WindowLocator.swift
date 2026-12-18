import CoreGraphics
import Foundation
import LiveCheckCore

/// Finds the copy's windows in `CGWindowListCopyWindowInfo`, filtered by the copy's PID (read-only).
enum WindowLocator {
    /// The normal-layer, on-screen windows of `pid`, largest first.
    static func windows(pid: pid_t) -> [CopyWindow] {
        list([.optionOnScreenOnly, .excludeDesktopElements], pid: pid)
    }

    /// Every normal-layer window of `pid`, on screen or not (a hidden app's windows too), largest first.
    static func allWindows(pid: pid_t) -> [CopyWindow] {
        list([.optionAll, .excludeDesktopElements], pid: pid)
    }

    /// Whether `pid` has an on-screen window of any layer over `point` (global top-left coordinates): a floating panel.
    static func hasWindow(pid: pid_t, over point: CGPoint) -> Bool {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
        return (info as? [[String: Any]] ?? []).contains { entry in
            guard (entry[kCGWindowOwnerPID as String] as? Int).map({ pid_t($0) }) == pid,
                  let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary) else { return false }
            return frame.contains(point)
        }
    }

    /// By title when given (titles need Screen Recording permission to be readable), else the largest window.
    static func window(pid: pid_t, title: String? = nil) -> CopyWindow? {
        let all = windows(pid: pid)
        if let title, let match = all.first(where: { $0.title == title }) {
            return match
        }
        return all.first
    }

    /// The owner PID of the frontmost on-screen normal-layer window of any app: a fresh window-server reading (the
    /// list is front to back), not a cached property. Owner PIDs need no Screen Recording permission.
    static func frontWindowOwnerPID() -> pid_t? {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return nil }
        let front = info.first { ($0[kCGWindowLayer as String] as? Int) == 0 }
        return (front?[kCGWindowOwnerPID as String] as? Int).map { pid_t($0) }
    }

    /// LIVEFREE: the share of `window` that no on-screen normal window in front of it covers (`WindowCoverage`).
    static func visibleShare(of window: CopyWindow) -> Double {
        guard let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return 0 }
        var above: [CGRect] = []
        for entry in info where (entry[kCGWindowLayer as String] as? Int) == 0 {
            if (entry[kCGWindowNumber as String] as? Int) == Int(window.id) {
                return WindowCoverage.visibleShare(of: window.bounds, under: above)
            }
            if let boundsInfo = entry[kCGWindowBounds as String] as? NSDictionary,
               let bounds = CGRect(dictionaryRepresentation: boundsInfo)
            {
                above.append(bounds)
            }
        }
        return 0
    }

    private static func list(_ options: CGWindowListOption, pid: pid_t) -> [CopyWindow] {
        guard let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return [] }
        return info.compactMap { entry in window(from: entry, pid: pid) }
            .sorted { $0.bounds.width * $0.bounds.height > $1.bounds.width * $1.bounds.height }
    }

    private static func window(from entry: [String: Any], pid: pid_t) -> CopyWindow? {
        guard let owner = entry[kCGWindowOwnerPID as String] as? Int, owner == Int(pid),
              let layer = entry[kCGWindowLayer as String] as? Int, layer == 0,
              let number = entry[kCGWindowNumber as String] as? Int,
              let boundsInfo = entry[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsInfo)
        else { return nil }
        return CopyWindow(
            id: CGWindowID(number), title: entry[kCGWindowName as String] as? String, bounds: bounds,
            isOnScreen: entry[kCGWindowIsOnscreen as String] as? Bool ?? false
        )
    }
}
