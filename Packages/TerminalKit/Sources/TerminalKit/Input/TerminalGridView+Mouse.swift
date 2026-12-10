import AppKit
import TerminalCore

/// Mouse buttons on the own terminal view (brief T11 B, TE-IN-07/09, ADR 0031 D7). Each press decides once what its
/// gesture does until the release: report to the program (`TerminalMouseRouter.reports`) or, for the left button,
/// select text; a selection finished with copy on select on (`inputBehavior`, FR-TERM-30) is copied at the release.
/// A ⌘-press over a link (T12, `+LinkClick`) is decided before both, then a plain press on a found image or folder
/// path (IMAGECLICK, FOLDERLINK, `+ImageClick`). The view shows the I-beam cursor
/// (the pointing hand over a ⌘-hovered link); a tracking area delivers `mouseMoved` for any-event tracking (1003) and
/// the ⌘-hover (`+LinkHover`), and `mouseExited`.
extension TerminalGridView {
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        cancelWaitingFolder(with: event)
        let diagLink = beginLinkClick(with: event, at: point)
        let diagPath = diagLink ? false : beginPathClick(with: event, at: point)
        diagLog("down count=\(event.clickCount) link=\(diagLink) path=\(diagPath) pending=\(mouse.pathClick != nil)")
        if diagLink || diagPath {
            return
        }
        if beginReporting(.left, with: event, at: point) {
            return
        }
        beginSelection(with: event, at: point)
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        switch mouse.gesture {
        case let .reporting(button):
            reportMotion(button, with: event, at: point)
        case .selecting:
            dropPathClick(ifOff: point)
            extendSelection(to: point)
            updateAutoScroll()
        case .path:
            handOverPathPress(with: event, at: point)
        case .link, nil:
            break
        }
    }

    override func mouseUp(with event: NSEvent) {
        diagLog("up pending=\(mouse.pathClick != nil) selected=\(hasSelection)")
        handOverPathPress(with: event, at: convert(event.locationInWindow, from: nil))
        let gesture = mouse.gesture
        mouse.gesture = nil
        stopAutoScroll()
        switch gesture {
        case let .link(target, pressed):
            finishLinkClick(target, pressed: pressed, at: convert(event.locationInWindow, from: nil))
            refreshLinkHover()
        case let .path(target, _, cell):
            openClickedPath(target, keptCell: cell)
            refreshLinkHover()
        case let .reporting(button):
            reportRelease(button, with: event, at: convert(event.locationInWindow, from: nil))
        case .selecting:
            // Frames during the press kept the selection; it is checked against the output once now, then copy on
            // select (KE-A).
            finishSelectionPress()
            finishPathClick(at: convert(event.locationInWindow, from: nil))
        case nil:
            break
        }
        finishCommandFolderClick(at: convert(event.locationInWindow, from: nil))
    }

    override func rightMouseDown(with event: NSEvent) {
        if !beginReporting(.right, with: event, at: convert(event.locationInWindow, from: nil)) {
            super.rightMouseDown(with: event)
        }
    }

    override func rightMouseDragged(with event: NSEvent) {
        if !continueReporting(.right, with: event) {
            super.rightMouseDragged(with: event)
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        if !finishReporting(.right, with: event) {
            super.rightMouseUp(with: event)
        }
    }

    override func otherMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let button = TerminalMouseRouter.otherButton(number: event.buttonNumber),
              beginReporting(button, with: event, at: point)
        else {
            super.otherMouseDown(with: event)
            return
        }
    }

    override func otherMouseDragged(with event: NSEvent) {
        guard let button = TerminalMouseRouter.otherButton(number: event.buttonNumber),
              continueReporting(button, with: event)
        else {
            super.otherMouseDragged(with: event)
            return
        }
    }

    override func otherMouseUp(with event: NSEvent) {
        guard let button = TerminalMouseRouter.otherButton(number: event.buttonNumber),
              finishReporting(button, with: event)
        else {
            super.otherMouseUp(with: event)
            return
        }
    }

    override func mouseMoved(with event: NSEvent) {
        trackLinkHover(with: event)
        diagLog("moved")
        guard mouse.gesture == nil, engine.modes.mouseTracking == .anyEvent else {
            return
        }
        reportMotion(.none, with: event, at: convert(event.locationInWindow, from: nil))
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas where area.owner === self {
            removeTrackingArea(area)
        }
        let options: NSTrackingArea.Options = [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect]
        addTrackingArea(NSTrackingArea(rect: .zero, options: options, owner: self, userInfo: nil))
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .iBeam)
        for rect in linkCursorRects {
            addCursorRect(rect, cursor: .pointingHand)
        }
    }
}

extension TerminalGridView {
    /// F1BISECT2 diagnostic only (never merged).
    func diagLog(_ what: String) {
        let line = "DIAG \(what) key=\(window?.isKeyWindow ?? false) active=\(NSApp.isActive) "
            + "gesture=\(mouse.gesture != nil) hover=\(linkHover.target != nil)"
        logger.info("\(line, privacy: .public)")
    }
}
