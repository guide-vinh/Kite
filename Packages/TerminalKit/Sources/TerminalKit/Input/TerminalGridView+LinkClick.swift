import AppKit
import TerminalCore

/// ⌘-click on links (brief T12 B2, TE-SEC-03, ADR 0031 D9, Q5). A left press with ⌘ over a link takes the gesture
/// before mouse reporting and selection, so nothing is reported or selected; the link opens on the release when the
/// pointer is still on the pressed cell (no drag). ⌘-click elsewhere behaves as without the link layer. What opens
/// is decided by `TerminalLinkRouting` and done by the injected `linkHandler`; only the decision kind is logged.
extension TerminalGridView {
    /// Starts a link gesture for a ⌘-press over a link; false when the press is not on one (or ⌘ is not held).
    func beginLinkClick(with event: NSEvent, at point: CGPoint) -> Bool {
        guard event.modifierFlags.contains(.command), mouse.gesture == nil, !drawnRows.isEmpty else {
            return false
        }
        let position = textPosition(at: point, granularity: .word)
        guard let target = TerminalLinkHit.link(at: position, in: engine.reader()) else {
            return false
        }
        mouse.gesture = .link(target, pressed: position)
        return true
    }

    /// The release of a link gesture: opens `target` when the release is on the pressed cell.
    func finishLinkClick(_ target: TerminalLinkTarget, pressed: TerminalTextPosition, at point: CGPoint) {
        guard textPosition(at: point, granularity: .word) == pressed else {
            logger.debug("Terminal link click dropped: the pointer moved off the link")
            return
        }
        openLink(target.uri)
    }

    /// Decides what `uri` does (`TerminalLinkRouting`) and hands it to `linkHandler`.
    func openLink(_ uri: String) {
        let action = TerminalLinkRouting.action(for: uri, projectRoot: projectRoot, localHostNames: localHostNames)
        logger.info("Terminal link click: \(action.logLabel, privacy: .public)")
        switch action {
        case let .openWeb(url):
            linkHandler.openWeb(url)
        case let .openInEditor(fileURL, line):
            linkHandler.openInEditor(fileURL, line: line)
        case let .revealInFinder(fileURL):
            linkHandler.revealInFinder(fileURL)
        case .ignore:
            break
        }
    }
}
