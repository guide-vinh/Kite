import AppKit
import os
import SwiftTerm
import TerminalCore

/// Installed as `TerminalView.terminalDelegate` in place of the `LocalProcessTerminalView` itself.
///
/// Forwards every delegate call to `target` (the view, so input and resize keep working) except:
/// - `clipboardCopy` (OSC 52 write): dropped — a program can never write the clipboard;
/// - `clipboardRead` (OSC 52 query): always `nil`, never forwarded — a program can never read the clipboard;
/// - `requestOpenLink`: never forwarded; on a ⌘-click a `file` link is routed like on the Kite engine
///   (`TerminalLinkRouting`: inside `projectRoot` → `fileLinkHandler.openInEditor`, else revealed; brief 49 P3),
///   anything else goes to `TerminalLinkPolicy`, and only `.open` reaches `linkOpener`;
/// - `setTerminalTitle`: sanitized by `TerminalTitleSanitizer`, also reported to `onTitleChange` (never sent back to
///   the process); a title that sanitizes to nothing is dropped, so the tab keeps its current title;
/// - `bell`: reported to `onBell`, never forwarded: the view's own implementation plays the system beep;
/// - `send`: also reported to `onUserInput` unless it is the terminal's own reply to a program (`KiteTerminalView`).
/// - `sizeChanged`: coalesced by `resizeThrottle` (A4) before it reaches `target`, whose `sizeChanged` is the only
///   `TIOCSWINSZ` after the spawn (`LocalProcessTerminalView.sizeChanged`, with the pixels from `getWindowSize()` for
///   the grid it then has). SwiftTerm's own grid and reflow change at once; only the program's SIGWINCH waits.
@MainActor
final class TerminalDelegateProxy: @preconcurrency TerminalViewDelegate {
    /// The view's own delegate implementation. Weak: the session owns the view.
    weak var target: (any TerminalViewDelegate)?
    var onTitleChange: ((String) -> Void)?
    /// The program rang the bell. Never forwarded to `target` (that one beeps).
    var onBell: (() -> Void)?
    /// The user typed or pasted (the reply path of `KiteTerminalView` is not this).
    var onUserInput: (() -> Void)?
    private let linkPolicy = TerminalLinkPolicy()
    private let linkOpener: any TerminalLinkOpening
    /// Where ⌘-clicked files go (editor or Finder; never launched); `nil`: `file` links are ignored.
    let fileLinkHandler: (any TerminalLinkHandling)?
    /// The session's project root (`TerminalConfiguration.projectRoot`), for `file` links and `path:line[:col]`.
    let projectRoot: String?
    private let localHostNames: [String]
    private let currentEvent: @MainActor () -> NSEvent?
    let logger: Logger
    /// The resolve-and-open task of the last ⌘-clicked `path:line[:col]` (`+PathLinks`; tests wait on it).
    var pathLinkTask: Task<Void, Never>?
    /// Folds a burst of grid changes into a few window-size changes; `SwiftTermSession` opens and closes it.
    let resizeThrottle: TerminalResizeThrottle
    /// The view whose grid changed last: the trailing send names it. Weak: the session owns the view.
    private weak var sizeSource: TerminalView?
    /// The shell runs (or ran): grid changes go through `resizeThrottle`.
    private(set) var isCoalescingResizes = false
    /// Inside `resizingAtOnce`: a change is sent at once (a zoom step).
    private var resizesAtOnce = false
    private static let fileScheme = "file"
    private static let schemeSeparator: Character = ":"

    /// - Parameters:
    ///   - fileLinkHandler, projectRoot: brief 49 P3 (see above); `localHostNames` count as this Mac in a `file` link.
    ///   - currentEvent: the event being handled when SwiftTerm asks to open a link (production:
    ///     `NSApplication.shared.currentEvent`). Only a left mouse-up with ⌘ counts as a ⌘-click.
    ///   - resizeClock: the resize throttle's clock (a seam: tests move it by hand).
    init(
        target: any TerminalViewDelegate,
        linkOpener: any TerminalLinkOpening,
        logger: Logger,
        fileLinkHandler: (any TerminalLinkHandling)? = nil,
        projectRoot: String? = nil,
        localHostNames: [String] = KiteLocalHostNames.current(),
        currentEvent: @escaping @MainActor () -> NSEvent? = { NSApplication.shared.currentEvent },
        resizeClock: TerminalResizeClock = .live
    ) {
        self.target = target
        self.linkOpener = linkOpener
        self.logger = logger
        self.fileLinkHandler = fileLinkHandler
        self.projectRoot = projectRoot
        self.localHostNames = localHostNames
        self.currentEvent = currentEvent
        resizeThrottle = TerminalResizeThrottle(clock: resizeClock)
        resizeThrottle.send = { [weak self] grid in
            guard let self, let source = sizeSource else {
                return
            }
            self.target?.sizeChanged(source: source, newCols: grid.columns, newRows: grid.rows)
        }
    }

    /// Before the shell runs, a change goes straight through (the view ignores it then; the spawn reads the grid
    /// itself); while it runs, `resizeThrottle` decides (`SwiftTermSession.start()` calls `noteSent` first).
    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        sizeSource = source
        guard isCoalescingResizes else {
            target?.sizeChanged(source: source, newCols: newCols, newRows: newRows)
            return
        }
        let grid = TerminalResizeGrid(columns: newCols, rows: newRows)
        if resizesAtOnce {
            resizeThrottle.sendNow(grid)
        } else {
            resizeThrottle.submit(grid)
        }
    }

    /// Runs `change` (a font change) with its grid change sent at once, not coalesced.
    func resizingAtOnce(_ change: () -> Void) {
        resizesAtOnce = true
        defer { resizesAtOnce = false }
        change()
    }

    /// The shell runs with `grid` (the spawn's size): changes are coalesced from now on, and the next one goes out at
    /// once.
    func startCoalescingResizes(from grid: TerminalResizeGrid) {
        isCoalescingResizes = true
        resizeThrottle.noteSent(grid)
    }

    /// The session exited or is closing: a pending trailing send is dropped and none follows.
    func closeResizes() {
        isCoalescingResizes = true
        resizeThrottle.close()
    }

    func setTerminalTitle(source: TerminalView, title: String) {
        let sanitized = TerminalTitleSanitizer.sanitize(title)
        guard !sanitized.isEmpty else {
            logger.debug("Ignored a terminal title with no printable characters")
            return
        }
        onTitleChange?(sanitized)
        target?.setTerminalTitle(source: source, title: sanitized)
    }

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {
        target?.hostCurrentDirectoryUpdate(source: source, directory: directory)
    }

    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        if (source as? KiteTerminalView)?.isForwardingTerminalReply != true {
            onUserInput?()
        }
        target?.send(source: source, data: data)
    }

    func scrolled(source: TerminalView, position: Double) {
        target?.scrolled(source: source, position: position)
    }

    /// Never forwarded: the view's own implementation opens any scheme via `NSWorkspace`.
    func requestOpenLink(source _: TerminalView, link: String, params _: [String: String]) {
        let isCommandClick = isCommandClick(currentEvent())
        if isCommandClick, isFileLink(link) {
            openFileLink(link)
            return
        }
        switch linkPolicy.decide(link: link, isCommandClick: isCommandClick) {
        case let .open(url):
            logger.debug("Opening a terminal link on a command-click")
            linkOpener.open(url)
        case let .ignore(reason):
            logger.debug("Ignored a terminal link: \(String(describing: reason), privacy: .public)")
        }
    }

    /// Reported, never forwarded: SwiftTerm's own `bell(source:)` plays the system beep, and Kite's bell has no sound.
    func bell(source _: TerminalView) {
        onBell?()
    }

    func clipboardCopy(source _: TerminalView, content _: Data) {
        logger.debug("Blocked an OSC 52 clipboard write")
    }

    func clipboardRead(source _: TerminalView) -> Data? {
        logger.debug("Blocked an OSC 52 clipboard read")
        return nil
    }

    func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {
        target?.iTermContent(source: source, content: content)
    }

    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {
        target?.rangeChanged(source: source, startY: startY, endY: endY)
    }

    /// True when `link`'s scheme is `file` (any case).
    private func isFileLink(_ link: String) -> Bool {
        guard let separator = link.firstIndex(of: Self.schemeSeparator) else {
            return false
        }
        return link[..<separator].lowercased() == Self.fileScheme
    }

    /// A ⌘-clicked `file` link, decided as on the Kite engine; without a file handler it is ignored.
    private func openFileLink(_ link: String) {
        guard let fileLinkHandler else {
            logger.debug("Ignored a terminal file link: no file handler")
            return
        }
        let action = TerminalLinkRouting.action(for: link, projectRoot: projectRoot, localHostNames: localHostNames)
        logger.info("Terminal link click: \(action.logLabel, privacy: .public)")
        TerminalLinkDispatch.perform(action, with: fileLinkHandler)
    }

    private func isCommandClick(_ event: NSEvent?) -> Bool {
        guard let event, event.type == .leftMouseUp else {
            return false
        }
        return event.modifierFlags.contains(.command)
    }
}
