import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// Step 50 X1b, plan §7.1: the replies the agents' startup probes get on each engine. `CSI ? u` gets none on either
/// (Kite: never answered; SwiftTerm: the kitty keyboard filter takes it out, x1a2), so crossterm's DA1-based check
/// sees "no keyboard enhancement"; OSC 10/11 report the theme's colours; DSR 6 and DECRQM 2026 are answered.
@MainActor
struct AgentReplyTests {
    typealias Sequences = AgentSequences

    private static func replies(to query: String, on kind: AgentEngineKind) throws -> String {
        let engine = try AgentEngines.make(kind)
        engine.output(query)
        return String(decoding: engine.takeSent(), as: UTF8.self)
    }

    /// The colour of an OSC 10/11 reply, 8 bits per channel, and whether it ended with ST or BEL.
    private static func reportedColor(_ reply: String, code: Int) throws -> (rgb: [Int], terminator: String) {
        let prefix = Sequences.osc + "\(code);rgb:"
        try #require(reply.hasPrefix(prefix), "\(reply.debugDescription)")
        let terminator = reply.hasSuffix(Sequences.bell) ? Sequences.bell : Sequences.stringTerminator
        try #require(reply.hasSuffix(terminator), "\(reply.debugDescription)")
        let body = reply.dropFirst(prefix.count).dropLast(terminator.count)
        let channels = body.split(separator: "/").compactMap { Int($0, radix: 16) }
        try #require(channels.count == 3, "\(reply.debugDescription)")
        // 16-bit (`rrrr`) or 8-bit (`rr`) channels.
        let shift = body.split(separator: "/").first?.count == 4 ? 8 : 0
        return (channels.map { $0 >> shift }, terminator)
    }

    private static let channelMaximum = 255.0

    /// The light theme's `color`, 8 bits per channel (the engines are made with the light theme).
    private static func themeChannels(_ color: KeyPath<TerminalTheme, TerminalColor>) throws -> [Int] {
        let value = try KiteSkyTheme.theme(.light)[keyPath: color]
        return [value.red, value.green, value.blue].map { Int(($0 * channelMaximum).rounded()) }
    }

    @Test(arguments: AgentEngineKind.allCases)
    func kittyQueryThenDeviceAttributesGetsOnlyTheDeviceAttributesReply(kind: AgentEngineKind) throws {
        let reply = try Self.replies(to: Sequences.kittyKeyboardQuery + Sequences.deviceAttributes, on: kind)
        #expect(reply.hasPrefix(Sequences.csi + "?") && reply.hasSuffix("c"), "\(reply.debugDescription)")
        #expect(!reply.contains("u"), "a kitty keyboard reply: \(reply.debugDescription)")
        let deviceAttributesOnly = try Self.replies(to: Sequences.deviceAttributes, on: kind)
        #expect(reply == deviceAttributesOnly)
    }

    @Test(arguments: AgentEngineKind.allCases)
    func foregroundQueryReportsTheThemeForeground(kind: AgentEngineKind) throws {
        let reply = try Self.reportedColor(Self.replies(to: Sequences.foregroundQuery, on: kind), code: 10)
        let expected = try Self.themeChannels(\.foreground)
        #expect(zip(reply.rgb, expected).allSatisfy { abs($0 - $1) <= 1 }, "\(reply.rgb) vs \(expected)")
    }

    @Test(arguments: AgentEngineKind.allCases)
    func backgroundQueryReportsTheThemeBackground(kind: AgentEngineKind) throws {
        let reply = try Self.reportedColor(Self.replies(to: Sequences.backgroundQuery, on: kind), code: 11)
        let expected = try Self.themeChannels(\.background)
        #expect(zip(reply.rgb, expected).allSatisfy { abs($0 - $1) <= 1 }, "\(reply.rgb) vs \(expected)")
    }

    @Test(arguments: AgentEngineKind.allCases)
    func cursorPositionReportGivesTheCursor(kind: AgentEngineKind) throws {
        let reply = try Self.replies(
            to: Sequences.position(row: 20, column: 5) + Sequences.cursorPositionQuery,
            on: kind
        )
        #expect(reply == Sequences.csi + "20;5R")
    }

    /// DECRPM: 2 (reset) outside a frame, 1 (set) inside one.
    @Test(arguments: AgentEngineKind.allCases)
    func synchronizedOutputQueryReportsTheMode(kind: AgentEngineKind) throws {
        let outside = try Self.replies(to: Sequences.synchronizedOutputQuery, on: kind)
        #expect(outside == Sequences.csi + "?2026;2$y")
        let inside = try Self.replies(
            to: Sequences.beginSynchronized + Sequences.synchronizedOutputQuery + Sequences.endSynchronized, on: kind
        )
        #expect(inside == Sequences.csi + "?2026;1$y")
    }

    /// The whole Codex-style probe run gets one reply per answered query, in order, and none for `CSI ? u`.
    @Test(arguments: AgentEngineKind.allCases)
    func probeRunGetsTheRepliesInOrder(kind: AgentEngineKind) throws {
        let reply = try Self.replies(to: CodexStyleFixture.probes, on: kind)
        let deviceAttributes = try Self.replies(to: Sequences.deviceAttributes, on: kind)
        let foreground = try Self.replies(to: Sequences.foregroundQuery, on: kind)
        let background = try Self.replies(to: Sequences.backgroundQuery, on: kind)
        let expected = deviceAttributes + foreground + background + Sequences.csi + "1;1R"
            + Sequences.csi + "?2026;2$y"
        #expect(reply == expected, "\(reply.debugDescription)")
    }
}
