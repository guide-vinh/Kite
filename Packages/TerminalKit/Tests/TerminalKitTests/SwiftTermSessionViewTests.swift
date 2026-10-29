import AppKit
import CoreKit
import Foundation
import SwiftTerm
@testable import TerminalKit
import Testing

/// View-level behaviour without a running process: bytes are fed straight into the terminal emulator.
@MainActor
struct SwiftTermSessionViewTests {
    private static let escape: UInt8 = 0x1B
    private static let bell: UInt8 = 0x07
    private static let smallFrame = NSRect(x: 0, y: 0, width: 200, height: 100)
    private static let largeFrame = NSRect(x: 0, y: 0, width: 900, height: 600)

    private func makeSession(
        policy: ClipboardWritePolicy = .deny,
        writer: SpyClipboardWriter = SpyClipboardWriter(),
        fontName: String = TerminalTestSupport.missingFontName
    ) throws -> SwiftTermSession {
        let configuration = try TerminalTestSupport.isolatedConfiguration(
            directory: FileManager.default.temporaryDirectory,
            shell: TerminalTestSupport.systemShell(),
            fontName: fontName
        )
        return TerminalTestSupport.makeSession(configuration, policy: policy, writer: writer)
    }

    private func osc(_ body: String) -> [UInt8] {
        [Self.escape, UInt8(ascii: "]")] + Array(body.utf8) + [Self.bell]
    }

    private func csi(_ body: String) -> [UInt8] {
        [Self.escape, UInt8(ascii: "[")] + Array(body.utf8)
    }

    private func feed(_ session: SwiftTermSession, _ bytes: [UInt8]) {
        session.terminalView.feed(byteArray: bytes[...])
    }

    @Test func viewIsTheSwiftTermNSViewWithTheProxyInstalled() throws {
        let session = try makeSession()
        let isNSView = session.view is NSView
        let isSwiftTermView = session.view is LocalProcessTerminalView
        let isSameView = session.view === session.terminalView
        // Compared via ObjectIdentifier outside the #expect macro: `===` on these existentials inside the
        // macro crashes the Swift 6.4 SIL generator.
        let installed = session.terminalView.terminalDelegate.map { ObjectIdentifier($0) }
        let target = session.delegateProxy.target.map { ObjectIdentifier($0) }
        #expect(isNSView)
        #expect(isSwiftTermView)
        #expect(isSameView)
        #expect(installed == ObjectIdentifier(session.delegateProxy))
        #expect(target == ObjectIdentifier(session.terminalView))
    }

    @Test func titleStartsAsShellNameAndFollowsOSCTwo() throws {
        let session = try makeSession()
        #expect(session.title == "sh")
        feed(session, osc("2;kite-title-update"))
        #expect(session.title == "kite-title-update")
        feed(session, osc("0;second-title"))
        #expect(session.title == "second-title")
    }

    @Test func oscFiftyTwoWriteIsRejectedByDefault() throws {
        let writer = SpyClipboardWriter()
        let session = try makeSession(writer: writer)
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        feed(session, osc("52;c;" + Data("hello".utf8).base64EncodedString()))
        #expect(writer.writes.isEmpty)
        #expect(spy.clipboardCopyCalls == 0)
        #expect(spy.sentBytes.isEmpty)
    }

    @Test func oscFiftyTwoWriteReachesWriterOnlyWhenAllowed() throws {
        let writer = SpyClipboardWriter()
        let session = try makeSession(policy: .allow, writer: writer)
        feed(session, osc("52;c;" + Data("hello".utf8).base64EncodedString()))
        #expect(writer.writes == ["hello"])
    }

    @Test func oscFiftyTwoReadSendsNothingBack() throws {
        let session = try makeSession(policy: .allow)
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        feed(session, osc("52;c;?"))
        #expect(spy.sentBytes.isEmpty)
        #expect(spy.clipboardReadCalls == 0)
    }

    /// Positive control: proves the spy really sees response bytes (device status report → cursor position).
    @Test func spyObservesTerminalResponses() throws {
        let session = try makeSession()
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        feed(session, csi("6n"))
        #expect(!spy.sentBytes.isEmpty)
    }

    /// SwiftTerm v1.19.0 answers CSI 20 t / 21 t itself (Terminal.cmdWindowOptions) with a fixed EMPTY report
    /// (`ESC ] L ESC \` / `ESC ] l ESC \`), not via `windowCommand`. The title content is never echoed.
    /// See the report: "no response bytes at all" is not achievable without filtering `send`.
    @Test(arguments: [("20t", UInt8(ascii: "L")), ("21t", UInt8(ascii: "l"))])
    func titleReportsNeverEchoTheTitle(sequence: String, label: UInt8) throws {
        let session = try makeSession()
        feed(session, osc("2;secret-title") + osc("1;secret-icon"))
        let spy = SpyTerminalDelegate()
        session.delegateProxy.target = spy
        feed(session, csi(sequence))
        let sent = String(decoding: spy.sentBytes, as: UTF8.self)
        #expect(!sent.contains("secret"))
        #expect(spy.sentBytes == [Self.escape, UInt8(ascii: "]"), label, Self.escape, UInt8(ascii: "\\")])
    }

    @Test func respondsToStandardEditSelectors() throws {
        let session = try makeSession()
        let view = try #require(session.view as? NSView)
        #expect(view.responds(to: NSSelectorFromString("copy:")))
        #expect(view.responds(to: NSSelectorFromString("paste:")))
        #expect(view.responds(to: #selector(NSResponder.selectAll(_:))))
    }

    @Test func largerFrameGivesMoreColumnsAndRows() throws {
        let session = try makeSession()
        let view = session.terminalView
        view.frame = Self.smallFrame
        let small = (cols: view.getTerminal().cols, rows: view.getTerminal().rows)
        view.frame = Self.largeFrame
        let large = (cols: view.getTerminal().cols, rows: view.getTerminal().rows)
        #expect(large.cols > small.cols)
        #expect(large.rows > small.rows)
    }

    @Test func missingFontFallsBackToMonospacedSystemFontKeepingSize() throws {
        let session = try makeSession()
        let expected = NSFont.monospacedSystemFont(ofSize: TerminalTestSupport.fontSize, weight: .regular)
        #expect(Double(session.terminalView.font.pointSize) == TerminalTestSupport.fontSize)
        #expect(session.terminalView.font.fontName == expected.fontName)
    }

    @Test func existingFontIsUsed() throws {
        let installed = try #require(NSFont.userFixedPitchFont(ofSize: TerminalTestSupport.fontSize))
        let session = try makeSession(fontName: installed.fontName)
        #expect(session.terminalView.font.fontName == installed.fontName)
        #expect(Double(session.terminalView.font.pointSize) == TerminalTestSupport.fontSize)
    }
}
