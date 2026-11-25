import Foundation
import LiveCheckCore
import Testing

/// Brief LC2-p1: secure input readings, the password prompt's marker, the network watch over the process tree, the
/// readout names, and the NOT RUN catalog entries.
struct L2SecureNetworkTests {
    @Test func secureInputIsAttributedToItsHolder() {
        let copy: Int32 = 4242
        let held = SecureInputReading(isEnabled: true, dictionary: [SecureInputReading.pidKey: NSNumber(value: copy)])
        #expect(held.holderPID == copy && held.isHeld(by: copy) && !held.isHeldByOther(than: copy))
        let other = SecureInputReading(isEnabled: true, dictionary: [SecureInputReading.pidKey: NSNumber(value: 99)])
        #expect(!other.isHeld(by: copy) && other.isHeldByOther(than: copy))
        let off = SecureInputReading(isEnabled: false, dictionary: [SecureInputReading.pidKey: NSNumber(value: 0)])
        #expect(off.holderPID == nil && !off.isHeld(by: copy) && !off.isHeldByOther(than: copy))
        let unnamed = SecureInputReading(isEnabled: true, dictionary: nil)
        #expect(unnamed.isHeld(by: copy) && unnamed.isHeldByOther(than: copy))
        #expect(held.summary == "IsSecureEventInputEnabled true, kCGSSessionSecureInputPID 4242")
    }

    @Test func secretPromptEndsAreReadButNotTheTypedLine() {
        let command = L2SecretPrompt.command(timeoutSeconds: 20)
        #expect(command == "read -s -t 20 l2_secret && printf 'L2-sec:%s\\n' return || printf 'L2-sec:%s\\n' timeout")
        #expect(L2SecretPrompt.ending(in: "$ \(command)\n") == nil)
        #expect(L2SecretPrompt.ending(in: "$ \(command)\nL2-sec:return\n$ ") == L2SecretPrompt.returnWord)
        #expect(L2SecretPrompt.ending(in: "$ \(command)\nL2-sec:timeout\n") == L2SecretPrompt.timeoutWord)
    }

    @Test func networkTargetsAreTheCopyAndEveryProcessBelowIt() {
        let ps = """
          100     1 /Applications/Other.app/Contents/MacOS/Other
          200     1 /x/KiteAgentCheck.app/Contents/MacOS/KiteAgentCheck
          210   200 -zsh
          220   210 /s/interp/claude/bash /s/bin/claude --name alpha
          230   220 sleep 1
          240   200 -zsh
          300   100 /bin/sleep 5
        """
        #expect(NetworkTargets.pids(root: 200, psOutput: ps) == [200, 210, 220, 230, 240])
        #expect(NetworkTargets.pids(root: 999, psOutput: ps) == [999])
        #expect(NetworkTargets.lsofArguments(pids: [200, 210]) == ["-nP", "-a", "-p", "200,210", "-i"])
    }

    @Test func statusOneStillReportsTheSocketsOfTheOthers() {
        let line = "bash 220 tester 3u IPv4 0x1 0t0 TCP 10.0.0.2:5000->198.51.100.9:443 (ESTABLISHED)"
        let reading = NetworkReading.from(status: 1, output: line, errorOutput: "")
        #expect(reading.hasSockets && reading.summary == "network: TCP 198.51.100.9:443 (ESTABLISHED)")
        #expect(NetworkReading.from(status: 1, output: "", errorOutput: "") == .sockets([]))
    }

    @Test func readoutsSitNextToTheScreenshots() {
        #expect(EvidenceNaming.readoutName(checkID: "L2.ai.rows", index: 1) == "L2.ai.rows-ax.txt")
        #expect(EvidenceNaming.readoutName(checkID: "L2.ai.rows", index: 3) == "L2.ai.rows-ax-3.txt")
        #expect(EvidenceNaming.readoutName(checkID: "a/b", index: 1) == "a_b-ax.txt")
    }

    @Test func unsafeChecksAreNotRunWithTheirReason() throws {
        let catalog = CheckCatalog()
        for id in ["L2.ai.facts", "L2.hub.default", "L2.hub.notice"] {
            let check = try #require(catalog.check(id: id))
            guard case let .notRun(reason) = check.effectiveRequirement(prerequisiteExists: { _ in true }) else {
                Issue.record("\(id) should be NOT RUN by its definition")
                continue
            }
            #expect(reason.hasPrefix("not run safely: "), "\(id)")
            #expect(!reason.hasPrefix("copy not frontmost") && !reason.contains("/Users/"))
        }
        let hub = try #require(catalog.check(id: "L2.hub.default"))
        #expect(hub.requirement == .notRun(CheckCatalog.hubReason))
        let inactive = try #require(catalog.check(id: "L2.ai.inactive"))
        guard case let .needsPerson(reason) = inactive.requirement else {
            Issue.record("L2.ai.inactive should need a person")
            return
        }
        #expect(reason.contains("another app frontmost"))
    }
}
