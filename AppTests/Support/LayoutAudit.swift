import AppKit
import Testing

/// Judges the layout of a hosted, settled window: truncated text, overlapping siblings, content outside its window or
/// parent, and (given the window's capture) text below WCAG AA contrast, except text covered by something drawn above
/// it (`CoveredTextProbe`) or under the frontmost popup card's scrim (`ModalScrimCover`). Call it after the window has
/// settled, e.g. with the bitmap `SnapshotRenderer.capture` returns.
@MainActor
enum LayoutAudit {
    /// What one audit saw.
    struct Result {
        let elements: [LayoutElement]
        let findings: [LayoutFinding]
        /// The element walk stopped at `LayoutAuditLimits.maximumElements` or `maximumDepth`.
        let reachedLimit: Bool
    }

    /// Every finding in `window`. Contrast is checked only with a `bitmap` of the window: its whole frame (as
    /// `SnapshotRenderer.capture` returns it) or its content view (as `PixelProbe` draws it).
    static func findings(in window: NSWindow, bitmap: NSBitmapImageRep?) -> [LayoutFinding] {
        audit(window, bitmap: bitmap).findings
    }

    /// Records one issue per finding that no entry of `exceptions` accepts, named by `name`, and one if the walk
    /// reached its limit (the audit then saw only part of the window).
    static func expectNoFindings(
        in window: NSWindow,
        bitmap: NSBitmapImageRep?,
        snapshot name: String,
        exceptions: [LayoutAuditException] = LayoutAuditException.all,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let result = audit(window, bitmap: bitmap)
        if result.reachedLimit {
            Issue.record(
                "\(name): the layout walk stopped at \(result.elements.count) elements (LayoutAuditLimits)",
                sourceLocation: sourceLocation
            )
        }
        for finding in result.findings where !exceptions.contains(where: { $0.matches(finding, snapshot: name) }) {
            Issue.record("\(name): \(finding)", sourceLocation: sourceLocation)
        }
    }

    /// The elements and findings of `window`.
    static func audit(_ window: NSWindow, bitmap: NSBitmapImageRep?) -> Result {
        let collected = LayoutElementCollector.collect(in: window)
        let elements = LayoutChecks.onScreen(collected.elements)
        var findings = LayoutChecks.truncations(elements)
            + LayoutChecks.overlaps(elements)
            + LayoutChecks.outOfBounds(elements, contentRect: contentRect(of: window))
        if let sampler = bitmap.flatMap({ makeSampler(for: $0, window: window) }) {
            let probe = CoveredTextProbe(window: window, capture: sampler, owners: collected.owners)
            let scrim = ModalScrimCover(window: window)
            findings += LayoutChecks.contrast(elements, sample: sampler.sample) { element in
                scrim.covers(element) || probe.isCovered(element)
            }
        }
        return Result(elements: elements, findings: findings, reachedLimit: collected.reachedLimit)
    }

    /// The content view's frame in window coordinates (origin top-left of the window's frame).
    static func contentRect(of window: NSWindow) -> CGRect {
        guard let content = window.contentView else {
            return .zero
        }
        let rect = content.convert(content.bounds, to: nil)
        return CGRect(x: rect.minX, y: window.frame.height - rect.maxY, width: rect.width, height: rect.height)
    }

    /// A sampler placing `bitmap` over the window's frame, or over its content view when its height is that of the
    /// content view.
    private static func makeSampler(for bitmap: NSBitmapImageRep, window: NSWindow) -> TextContrastSampler? {
        let width = window.frame.width
        guard width > 0, bitmap.pixelsWide > 0 else {
            return nil
        }
        let pointHeight = Double(bitmap.pixelsHigh) * width / Double(bitmap.pixelsWide)
        let content = contentRect(of: window)
        let coversContent = abs(pointHeight - content.height) < abs(pointHeight - window.frame.height)
        return TextContrastSampler(bitmap: bitmap, pointWidth: width, origin: coversContent ? content.origin : .zero)
    }
}
