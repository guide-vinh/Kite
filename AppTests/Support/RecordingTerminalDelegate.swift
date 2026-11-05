import Foundation
import SwiftTerm

/// A SwiftTerm view's delegate that records every byte the view would write to the shell (no process runs).
@MainActor
final class RecordingTerminalDelegate: @preconcurrency TerminalViewDelegate {
    private(set) var sentBytes: [UInt8] = []

    func sizeChanged(source _: TerminalView, newCols _: Int, newRows _: Int) {}
    func setTerminalTitle(source _: TerminalView, title _: String) {}
    func hostCurrentDirectoryUpdate(source _: TerminalView, directory _: String?) {}

    func send(source _: TerminalView, data: ArraySlice<UInt8>) {
        sentBytes.append(contentsOf: data)
    }

    func scrolled(source _: TerminalView, position _: Double) {}
    func requestOpenLink(source _: TerminalView, link _: String, params _: [String: String]) {}
    func bell(source _: TerminalView) {}
    func clipboardCopy(source _: TerminalView, content _: Data) {}
    func iTermContent(source _: TerminalView, content _: ArraySlice<UInt8>) {}
    func rangeChanged(source _: TerminalView, startY _: Int, endY _: Int) {}
}
