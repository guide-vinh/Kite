import AppKit
import CoreKit

/// The host's commands and appearance changes, forwarded to the current session.
public extension TerminalSurface {
    /// Runs `action` on the current session; `false` when it did nothing (no session, nothing to select or copy, no
    /// prompt that way, the view already there, or no find bar answered).
    @discardableResult
    func perform(_ action: TerminalAction) -> Bool {
        guard let session else {
            return false
        }
        switch action {
        case .showFind:
            return showFindBar()
        case .clear:
            session.clearScrollback()
            return true
        case let .jumpToPrompt(direction):
            return session.jumpToPrompt(direction)
        case let .jumpToAgentTurn(direction):
            return session.jumpToAgentTurn(direction)
        case .copyClean:
            return session.copyCleanSelection()
        case .selectLastCommandOutput:
            return session.selectLastCommandOutput()
        case let .moveViewport(move):
            return session.moveViewport(move)
        }
    }

    /// Applies the parts of `appearance` that differ from what the current session has (a `nil` theme keeps the
    /// session's colors). New sessions read `host.appearance` instead. Nothing without a session.
    func apply(_ appearance: TerminalAppearance) {
        guard let session, let current = sessionAppearance else {
            return
        }
        var applied = current
        if let theme = appearance.theme, theme != current.theme {
            session.apply(theme: theme)
            applied.theme = theme
        }
        if appearance.fontName != current.fontName || appearance.fontSize != current.fontSize {
            session.apply(fontName: appearance.fontName, size: appearance.fontSize)
            applied.fontName = appearance.fontName
            applied.fontSize = appearance.fontSize
        }
        if appearance.cursor != current.cursor {
            session.apply(cursor: appearance.cursor)
            applied.cursor = appearance.cursor
        }
        sessionAppearance = applied
    }

    // MARK: Private

    /// Sends the standard "show find interface" text-finder action to the terminal: to the window's first responder
    /// when it is inside the session's view, else to that view.
    private func showFindBar() -> Bool {
        guard let hostedView else {
            return false
        }
        var target: NSResponder = hostedView
        if let responder = hostedView.window?.firstResponder as? NSView, responder.isDescendant(of: hostedView) {
            target = responder
        }
        let sender = NSMenuItem()
        sender.tag = NSTextFinder.Action.showFindInterface.rawValue
        return target.tryToPerform(#selector(NSResponder.performTextFinderAction(_:)), with: sender)
    }
}
