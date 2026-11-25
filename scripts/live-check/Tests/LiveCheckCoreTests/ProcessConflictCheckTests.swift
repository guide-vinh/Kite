import LiveCheckCore
import Testing

struct ProcessConflictCheckTests {
    let check = ProcessConflictCheck(identity: CopyIdentity())
    let copyPath = "/tmp/agent/KiteAgentCheck.app/Contents/MacOS/KiteAgentCheck"
    let usersKite = RunningProcess(
        pid: 10,
        executablePath: "/Apps/Kite.app/Contents/MacOS/Kite",
        bundleID: "com.kite.app"
    )

    func copy(pid: Int32 = 20, path: String? = nil, bundleID: String? = "com.kite.app.agentcheck") -> RunningProcess {
        RunningProcess(pid: pid, executablePath: path ?? copyPath, bundleID: bundleID)
    }

    @Test func beforeLaunchTheUsersKiteIsNoConflict() {
        #expect(check.conflicts(in: [usersKite], expectedPID: nil, expectedExecutablePath: copyPath).isEmpty)
    }

    @Test func beforeLaunchAnyProcessWithOurNameOrIdConflicts() {
        let byName = RunningProcess(pid: 30, executablePath: "/elsewhere/KiteAgentCheck", bundleID: nil)
        let byID = RunningProcess(pid: 31, executablePath: "/elsewhere/Other", bundleID: "com.kite.app.agentcheck")
        let found = check.conflicts(in: [usersKite, byName, byID], expectedPID: nil, expectedExecutablePath: copyPath)
        #expect(found == [
            .otherProcessWithExecutableName(pid: 30, path: "/elsewhere/KiteAgentCheck"),
            .otherProcessWithBundleID(pid: 31, path: "/elsewhere/Other"),
        ])
    }

    @Test func afterLaunchOurPIDIsFine() {
        #expect(check.conflicts(in: [usersKite, copy()], expectedPID: 20, expectedExecutablePath: copyPath).isEmpty)
    }

    @Test func addressingTheUsersKiteIsAlwaysRefused() {
        let found = check.conflicts(in: [usersKite], expectedPID: 10, expectedExecutablePath: copyPath)
        #expect(found == [.addressedPIDIsProtected(pid: 10)])
    }

    @Test func addressedPIDMustRunAndBeOurs() {
        #expect(check.conflicts(in: [usersKite], expectedPID: 99, expectedExecutablePath: copyPath)
            == [.addressedPIDNotRunning(pid: 99)])
        #expect(check.conflicts(in: [copy(bundleID: "com.other")], expectedPID: 20, expectedExecutablePath: copyPath)
            .contains(.addressedPIDWrongBundleID(pid: 20, found: "com.other")))
        #expect(check.conflicts(
            in: [copy(path: "/x/KiteAgentCheck")],
            expectedPID: 20,
            expectedExecutablePath: copyPath
        )
            == [.addressedPIDWrongPath(pid: 20, found: "/x/KiteAgentCheck")])
    }

    @Test func aSecondCopyConflictsAfterLaunch() {
        let found = check.conflicts(in: [copy(), copy(pid: 21)], expectedPID: 20, expectedExecutablePath: copyPath)
        #expect(found == [.otherProcessWithExecutableName(pid: 21, path: copyPath)])
    }
}

struct ProcessListParserTests {
    @Test func parsesPIDsAndPathsWithSpaces() {
        let output = """
            1 /sbin/launchd
          512 /Applications/Some App.app/Contents/MacOS/Some App
        garbage line
        77
        """
        let parsed = ProcessListParser.parse(output)
        #expect(parsed == [
            RunningProcess(pid: 1, executablePath: "/sbin/launchd", bundleID: nil),
            RunningProcess(
                pid: 512,
                executablePath: "/Applications/Some App.app/Contents/MacOS/Some App",
                bundleID: nil
            ),
        ])
        #expect(parsed[1].executableName == "Some App")
    }
}

struct ProcessSampleTests {
    @Test func parsesOneLine() {
        #expect(ProcessSample.parse("  204800   3.5\n") == ProcessSample(residentKiB: 204_800, cpuPercent: 3.5))
    }

    @Test(arguments: ["", "abc 1", "1 2\n3 4", "100"])
    func rejectsOtherOutput(output: String) {
        #expect(ProcessSample.parse(output) == nil)
    }
}
