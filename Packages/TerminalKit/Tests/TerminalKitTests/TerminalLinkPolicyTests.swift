import Foundation
@testable import TerminalKit
import Testing

struct TerminalLinkPolicyTests {
    private let policy = TerminalLinkPolicy()

    private func decide(_ link: String, command: Bool = true) -> TerminalLinkDecision {
        policy.decide(link: link, isCommandClick: command)
    }

    @Test(arguments: [
        "https://example.com",
        "http://example.com/path?query=1#fragment",
        "https://example.com:8443/a/b",
        "https://127.0.0.1/",
    ])
    func httpAndHttpsOpenOnCommandClick(link: String) throws {
        let url = try #require(URL(string: link))
        #expect(decide(link) == .open(url))
    }

    @Test(arguments: ["https://example.com", "http://example.com", "javascript:alert(1)", ""])
    func nothingOpensWithoutCommand(link: String) {
        #expect(decide(link, command: false) == .ignore(.notCommandClick))
    }

    @Test(arguments: ["HTTPS://example.com/", "Http://example.com/", "hTtPs://example.com/x"])
    func schemeIsCaseInsensitive(link: String) throws {
        let url = try #require(URL(string: link))
        #expect(decide(link) == .open(url))
    }

    @Test(arguments: [
        "file:///Applications/Calculator.app",
        "file:///bin/sh",
        "file:///tmp/../../bin/sh",
        "file://localhost/etc/passwd",
        "FILE:///System/Applications/Utilities/Terminal.app",
    ])
    func fileLinksAreIgnored(link: String) {
        #expect(decide(link) == .ignore(.unsupportedScheme))
    }

    @Test(arguments: [
        "javascript:alert(1)",
        "data:text/html;base64,PHNjcmlwdD4=",
        "x-apple.systempreferences:com.apple.preference.security",
        "x-apple-helpviewer://help/topic",
        "ssh://user@example.com",
        "mailto:someone@example.com",
        "vscode://file/tmp/x",
        "tel:+15555550100",
        "ftp://example.com/file",
        "kite-custom-app://open",
    ])
    func otherSchemesAreIgnored(link: String) {
        #expect(decide(link) == .ignore(.unsupportedScheme))
    }

    @Test(arguments: ["example.com", "www.example.com/path", "/etc/passwd", "./run.sh", "~/Documents", "//example.com"])
    func linksWithoutSchemeAreIgnored(link: String) {
        #expect(decide(link) == .ignore(.missingScheme))
    }

    @Test(arguments: ["http://", "https://", "https:///path", "http:example.com", "https:"])
    func httpWithoutHostIsIgnored(link: String) {
        #expect(decide(link) == .ignore(.missingHost))
    }

    @Test func linkAtTheLimitOpensAndOneByteMoreIsIgnored() throws {
        let prefix = "https://example.com/"
        let atLimit = prefix + String(repeating: "a", count: TerminalKitLimits.maxLinkLength - prefix.utf8.count)
        #expect(atLimit.utf8.count == TerminalKitLimits.maxLinkLength)
        let url = try #require(URL(string: atLimit))
        #expect(decide(atLimit) == .open(url))
        #expect(decide(atLimit + "a") == .ignore(.tooLong))
    }

    @Test func lengthIsCountedInUTF8Bytes() {
        let prefix = "https://example.com/"
        let multiByte = String(repeating: "é", count: TerminalKitLimits.maxLinkLength / 2)
        #expect((prefix + multiByte).count < TerminalKitLimits.maxLinkLength)
        #expect(decide(prefix + multiByte) == .ignore(.tooLong))
    }

    @Test(arguments: [
        "https://example.com/a\nb",
        "https://example.com/a\rb",
        "https://example.com/a\tb",
        "https://example.com/a b",
        " https://example.com",
        "https://example.com/\u{1B}[31m",
        "https://example.com/\u{07}",
        "https://example.com/\u{00}",
        "https://example.com/\u{7F}",
        "https://example.com/\u{9B}",
        "https://exa\u{202E}mple.com",
        "https://example.com/\u{00A0}",
    ])
    func whitespaceAndControlCharactersAreIgnored(link: String) {
        #expect(decide(link) == .ignore(.invalidCharacter))
    }

    @Test func emptyLinkIsIgnored() {
        #expect(decide("") == .ignore(.empty))
    }

    @Test(arguments: ["https://exa[mple.com", "http://[::1"])
    func malformedHttpLinksAreIgnored(link: String) {
        #expect(decide(link) == .ignore(.malformed))
    }
}
