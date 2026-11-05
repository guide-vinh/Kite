import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// ⌘-click on the real view (brief T12 B tests 2–3, TE-SEC-03): the spy `TerminalLinkHandling` gets the right call or
/// none; ⌘ over a link wins over mouse reporting and selection; a drag off the link does not open it. No test opens a
/// real URL or file.
@MainActor
struct GridLinkClickTests {
    /// URIs that must never open (TE-SEC-03).
    nonisolated static let refusedURIs = [
        "javascript:alert(1)", "data:text/html,hi", "ssh://example.com", "x-man-page://ls", "vscode://file/a",
        "https://", "file://other-host.example/etc/hosts",
    ]

    private static func harness(_ text: String = LinkTestContent.line) throws -> GridMouseHarness {
        let harness = try GridMouseHarness()
        harness.feed(text)
        return harness
    }

    @Test func commandClickOnOSC8WebLinkOpensIt() throws {
        let harness = try Self.harness()
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        #expect(try harness.links.calls == [.openWeb(#require(URL(string: LinkTestContent.osc8URI)))])
        #expect(!harness.view.hasSelection)
    }

    @Test func commandClickOnDetectedURLOpensIt() throws {
        let harness = try Self.harness()
        try harness.click(column: 30.5, row: 0.5, modifiers: .command)
        #expect(try harness.links.calls == [.openWeb(#require(URL(string: LinkTestContent.detectedURI)))])
    }

    @Test func plainClickOnALinkOpensNothing() throws {
        let harness = try Self.harness()
        try harness.click(column: 1.5, row: 0.5)
        try harness.click(column: 30.5, row: 0.5)
        #expect(harness.links.calls.isEmpty)
    }

    @Test(arguments: refusedURIs)
    func commandClickOnARefusedSchemeOpensNothing(uri: String) throws {
        let harness = try Self.harness(LinkTestContent.osc8(uri))
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        #expect(harness.links.calls.isEmpty, "\(uri)")
    }

    @Test func uriWithSpacesIsIgnored() {
        let action = TerminalLinkRouting.action(
            for: "https://exa mple.com/", projectRoot: nil, localHostNames: []
        )
        #expect(action == .ignore(.characters))
    }

    @Test func commandDragOffTheLinkOpensNothing() throws {
        let harness = try Self.harness()
        try harness.drag(from: (1.5, 0.5), through: [(10.5, 2.5)], modifiers: .command)
        #expect(harness.links.calls.isEmpty)
        #expect(!harness.view.hasSelection)
    }

    @Test func commandClickOnALinkWithMouseReportingSendsNothing() throws {
        let harness = try Self.harness()
        harness.feed("\u{1B}[?1000h\u{1B}[?1006h")
        harness.clearBytes()
        try harness.click(column: 1.5, row: 0.5, modifiers: .command)
        #expect(harness.bytes.isEmpty)
        #expect(harness.links.calls.count == 1)
    }

    @Test func commandClickOffALinkWithMouseReportingStillReports() throws {
        let harness = try Self.harness()
        harness.feed("\u{1B}[?1000h\u{1B}[?1006h")
        harness.clearBytes()
        try harness.click(column: 8.5, row: 0.5, modifiers: .command)
        #expect(String(decoding: harness.bytes, as: UTF8.self) == "\u{1B}[<0;9;1M\u{1B}[<0;9;1m")
        #expect(harness.links.calls.isEmpty)
    }

    @Test func commandClickInTheScrollbackViewportOpensTheShownLink() throws {
        let harness = try Self.harness()
        harness.feedLines(40)
        harness.view.scrollViewport(by: 30)
        let row = 0 - harness.view.viewport.topLine
        try harness.click(column: 1.5, row: Double(row) + 0.5, modifiers: .command)
        #expect(try harness.links.calls == [.openWeb(#require(URL(string: LinkTestContent.osc8URI)))])
    }
}
