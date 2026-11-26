import Foundation
import LiveCheckCore
import Testing

@Suite("Network watch")
struct NetworkWatchTests {
    static let fixture = """
    COMMAND     PID   USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
    KiteAgent 4242 tester   21u  IPv4 0x1a2b3c4d5e6f7a8b      0t0  TCP 192.168.1.20:50123->203.0.113.7:443 (ESTABLISHED)
    KiteAgent 4242 tester   22u  IPv6 0x1a2b3c4d5e6f7a8c      0t0  TCP [::1]:50124->[::1]:8080 (SYN_SENT)
    KiteAgent 4242 tester   23u  IPv4 0x1a2b3c4d5e6f7a8d      0t0  UDP *:5353
    KiteAgent 4242 tester   24u  IPv4 0x1a2b3c4d5e6f7a8e      0t0  TCP 127.0.0.1:7000 (LISTEN)
    """

    @Test func parsesConnectedUnconnectedAndListeningSockets() {
        let sockets = LsofNetworkParser.parse(Self.fixture)
        #expect(sockets == [
            NetworkSocket(proto: "TCP", local: "192.168.1.20:50123", remote: "203.0.113.7:443", state: "ESTABLISHED"),
            NetworkSocket(proto: "TCP", local: "[::1]:50124", remote: "[::1]:8080", state: "SYN_SENT"),
            NetworkSocket(proto: "UDP", local: "*:5353", remote: nil, state: nil),
            NetworkSocket(proto: "TCP", local: "127.0.0.1:7000", remote: nil, state: "LISTEN"),
        ])
    }

    @Test func summaryShowsOnlyTheRemoteOfConnectedSockets() {
        let reading = NetworkReading.from(status: 0, output: Self.fixture, errorOutput: "")
        #expect(reading.summary.hasPrefix("network: TCP 203.0.113.7:443 (ESTABLISHED); TCP [::1]:8080 (SYN_SENT)"))
        #expect(!reading.summary.contains("192.168.1.20"))
        #expect(reading.summary.contains("UDP *:5353 (no remote; local)"))
    }

    @Test func emptyOutputAndHeaderOnlyMeanNoSocket() {
        #expect(LsofNetworkParser.parse("").isEmpty)
        #expect(LsofNetworkParser.parse("COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME\n").isEmpty)
        let none = NetworkReading.from(status: 1, output: "", errorOutput: "")
        #expect(none == .sockets([]) && none.summary == "network: none" && !none.hasSockets)
    }

    @Test func otherFailuresAreUnreadable() {
        let reading = NetworkReading.from(status: 2, output: "", errorOutput: "lsof: no permission\n")
        #expect(reading == .unreadable("lsof exit 2: lsof: no permission"))
        #expect(reading.isUnreadable && reading.summary == "network: unreadable (lsof exit 2: lsof: no permission)")
    }

    @Test func summaryKeepsOnlyFindingsAndNamesCheckY() {
        var summary = RunSummary()
        summary.recordNetwork(.sockets([]), after: "A")
        let socket = NetworkSocket(proto: "TCP", local: "10.0.0.2:1", remote: "198.51.100.1:443", state: "ESTABLISHED")
        summary.recordNetwork(.sockets([socket]), after: "Y")
        summary.recordNetwork(.sockets([socket]), after: "B")
        #expect(summary.networkFindings.map(\.checkID) == ["Y", "B"])
        #expect(summary.networkFindings[0].markdown.contains("check Y's external-link Cancel path"))
        #expect(summary.networkFindings[1].markdown.contains("outside check Y's Cancel path"))
        #expect(summary.exitStatus == .success)
    }

    @Test func resultsMarkdownHasTheNetworkSection() {
        var summary = RunSummary()
        let empty = ResultsMarkdown.render(summary, header: [], screenshots: [:])
        #expect(empty.contains("\(ResultsMarkdown.networkHeading)\n\(ResultsMarkdown.networkNote)\n- none"))
        let socket = NetworkSocket(proto: "TCP", local: "10.0.0.2:1", remote: "198.51.100.1:443", state: "ESTABLISHED")
        summary.recordNetwork(.sockets([socket]), after: "C")
        let text = ResultsMarkdown.render(summary, header: [], screenshots: [:])
        #expect(text.contains("- after **C** (outside check Y's Cancel path): network: TCP 198.51.100.1:443"))
    }
}
