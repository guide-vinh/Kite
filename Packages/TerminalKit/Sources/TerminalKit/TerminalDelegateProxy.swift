import Foundation
import os
import SwiftTerm

/// Installed as `TerminalView.terminalDelegate` in place of the `LocalProcessTerminalView` itself.
///
/// Forwards every delegate call to `target` (the view, so input, resize and links keep working) except:
/// - `clipboardRead` (OSC 52 query): always `nil`, never forwarded — a program cannot read the clipboard;
/// - `clipboardCopy` (OSC 52 write): only through `ClipboardWritePolicy` + `ClipboardWriting`, denied by default;
/// - `setTerminalTitle`: also reported to `onTitleChange` (the title is never sent back to the process).
@MainActor
final class TerminalDelegateProxy: @preconcurrency TerminalViewDelegate {
    /// The view's own delegate implementation. Weak: the session owns the view.
    weak var target: (any TerminalViewDelegate)?
    var onTitleChange: ((String) -> Void)?
    private let clipboardWritePolicy: ClipboardWritePolicy
    private let clipboardWriter: any ClipboardWriting
    private let logger: Logger

    init(
        target: any TerminalViewDelegate,
        clipboardWritePolicy: ClipboardWritePolicy,
        clipboardWriter: any ClipboardWriting,
        logger: Logger
    ) {
        self.target = target
        self.clipboardWritePolicy = clipboardWritePolicy
        self.clipboardWriter = clipboardWriter
        self.logger = logger
    }

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
        target?.sizeChanged(source: source, newCols: newCols, newRows: newRows)
    }

    func setTerminalTitle(source: TerminalView, title: String) {
        onTitleChange?(title)
        target?.setTerminalTitle(source: source, title: title)
    }

    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {
        target?.hostCurrentDirectoryUpdate(source: source, directory: directory)
    }

    func send(source: TerminalView, data: ArraySlice<UInt8>) {
        target?.send(source: source, data: data)
    }

    func scrolled(source: TerminalView, position: Double) {
        target?.scrolled(source: source, position: position)
    }

    func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {
        target?.requestOpenLink(source: source, link: link, params: params)
    }

    func bell(source: TerminalView) {
        target?.bell(source: source)
    }

    func clipboardCopy(source _: TerminalView, content: Data) {
        guard clipboardWritePolicy == .allow else {
            logger.info("Rejected an OSC 52 clipboard write of \(content.count, privacy: .public) bytes")
            return
        }
        guard let text = String(data: content, encoding: .utf8) else {
            logger.info("Ignored an OSC 52 clipboard write that is not UTF-8")
            return
        }
        clipboardWriter.write(text)
    }

    func clipboardRead(source _: TerminalView) -> Data? {
        logger.info("Rejected an OSC 52 clipboard read request")
        return nil
    }

    func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {
        target?.iTermContent(source: source, content: content)
    }

    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {
        target?.rangeChanged(source: source, startY: startY, endY: endY)
    }
}
