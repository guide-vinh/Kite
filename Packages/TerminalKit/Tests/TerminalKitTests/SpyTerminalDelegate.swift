import Foundation
import SwiftTerm

/// Stands in for the view as the proxy's forwarding target: records bytes that would go to the process.
@MainActor
final class SpyTerminalDelegate: @preconcurrency TerminalViewDelegate {
    private(set) var sentBytes: [UInt8] = []
    private(set) var clipboardReadCalls = 0
    private(set) var clipboardCopyCalls = 0
    private(set) var requestOpenLinkCalls = 0
    private(set) var titles: [String] = []
    private(set) var bellCalls = 0

    func sizeChanged(source _: TerminalView, newCols _: Int, newRows _: Int) {}

    func setTerminalTitle(source _: TerminalView, title: String) {
        titles.append(title)
    }

    func hostCurrentDirectoryUpdate(source _: TerminalView, directory _: String?) {}

    func send(source _: TerminalView, data: ArraySlice<UInt8>) {
        sentBytes.append(contentsOf: data)
    }

    func scrolled(source _: TerminalView, position _: Double) {}

    func requestOpenLink(source _: TerminalView, link _: String, params _: [String: String]) {
        requestOpenLinkCalls += 1
    }

    func bell(source _: TerminalView) {
        bellCalls += 1
    }

    func clipboardCopy(source _: TerminalView, content _: Data) {
        clipboardCopyCalls += 1
    }

    func clipboardRead(source _: TerminalView) -> Data? {
        clipboardReadCalls += 1
        return Data("clipboard-secret".utf8)
    }

    func iTermContent(source _: TerminalView, content _: ArraySlice<UInt8>) {}
    func rangeChanged(source _: TerminalView, startY _: Int, endY _: Int) {}
}
