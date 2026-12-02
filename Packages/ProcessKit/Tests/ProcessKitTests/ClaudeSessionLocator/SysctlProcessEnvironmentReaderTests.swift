import CoreKit
import Darwin
import Foundation
@testable import ProcessKit
import Testing

/// The live `KERN_PROCARGS2` read, on a child this test starts with a controlled environment (never another
/// process): a copy of the system `bash`, signed ad hoc (macOS hides the environment of platform binaries, and Claude
/// Code is not one), waiting on its own `read` builtin (no grandchild). Only the recorded child is terminated.
/// Each test is skipped cleanly where `codesign` is not on the system path (the copy cannot be signed there).
@Suite(.serialized)
struct SysctlProcessEnvironmentReaderTests {
    static let canSignCopies = systemToolURL("codesign") != nil
    private static let folder = "/Volumes/Invented/claude-config"
    private static let waitScript = "read line"

    /// Starts `bash -c 'read line' <name>` with `environment`, runs `body` with its identity, then terminates that
    /// child and removes the copy.
    private static func withChild(
        environment: [String: String], name: String = "invented-agent",
        _ body: (AgentProcessIdentity) throws -> Void
    ) throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let child = Process()
        child.executableURL = try signedCopy(of: "bash", in: directory.url)
        child.arguments = ["-c", waitScript, name]
        child.environment = environment
        let input = Pipe()
        child.standardInput = input
        try child.run()
        defer {
            child.terminate()
            child.waitUntilExit()
        }
        let started = try #require(startTime(of: child.processIdentifier))
        try body(AgentProcessIdentity(pid: child.processIdentifier, startedAt: started, kind: .claude))
    }

    /// A copy of the system tool `name` (found on the system default PATH, `confstr(_CS_PATH)`), signed ad hoc.
    private static func signedCopy(of name: String, in directory: URL) throws -> URL {
        let copy = directory.appending(path: name)
        try FileManager.default.copyItem(at: systemTool(name), to: copy)
        let signing = Process()
        signing.executableURL = try systemTool("codesign")
        signing.arguments = ["--sign", "-", "--force", copy.path(percentEncoded: false)]
        signing.standardOutput = FileHandle.nullDevice
        signing.standardError = FileHandle.nullDevice
        try signing.run()
        signing.waitUntilExit() // test setup; the signing takes milliseconds
        try #require(signing.terminationStatus == 0)
        return copy
    }

    private static func systemTool(_ name: String) throws -> URL {
        try #require(systemToolURL(name))
    }

    private static func systemToolURL(_ name: String) -> URL? {
        let length = confstr(_CS_PATH, nil, 0)
        var bytes = [CChar](repeating: 0, count: length)
        _ = confstr(_CS_PATH, &bytes, length)
        let path = String(decoding: bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return path.split(separator: ":")
            .map { URL(filePath: String($0), directoryHint: .isDirectory).appending(path: name) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path(percentEncoded: false)) }
    }

    private static func startTime(of pid: pid_t) -> Date? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        return Date(timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec)
            + TimeInterval(info.pbi_start_tvusec) / 1_000_000)
    }

    @Test(.enabled(if: canSignCopies, "needs codesign on the system path"))
    func readsTheChildsOwnValue() throws {
        let log = RecordingFactsLog()
        try Self.withChild(environment: ["CLAUDE_CONFIG_DIR": Self.folder, "LC_ALL": "C"]) { process in
            let folder = SysctlProcessEnvironmentReader(log: log).claudeConfigFolder(of: process)
            #expect(folder?.path(percentEncoded: false) == Self.folder + "/")
        }
        #expect(log.events.isEmpty)
    }

    @Test(.enabled(if: canSignCopies, "needs codesign on the system path"))
    func anArgumentIsNotTheEnvironment() throws {
        try Self.withChild(environment: ["LC_ALL": "C"], name: "CLAUDE_CONFIG_DIR=\(Self.folder)") { process in
            #expect(SysctlProcessEnvironmentReader(log: RecordingFactsLog()).claudeConfigFolder(of: process) == nil)
        }
    }

    @Test(.enabled(if: canSignCopies, "needs codesign on the system path"))
    func aRelativeValueIsIgnored() throws {
        try Self.withChild(environment: ["CLAUDE_CONFIG_DIR": "relative/config"]) { process in
            #expect(SysctlProcessEnvironmentReader(log: RecordingFactsLog()).claudeConfigFolder(of: process) == nil)
        }
    }

    @Test(.enabled(if: canSignCopies, "needs codesign on the system path"))
    func anotherStartTimeIsNotRead() throws {
        let log = RecordingFactsLog()
        try Self.withChild(environment: ["CLAUDE_CONFIG_DIR": Self.folder]) { process in
            let reused = AgentProcessIdentity(
                pid: process.pid, startedAt: process.startedAt.addingTimeInterval(-3600), kind: .claude
            )
            #expect(SysctlProcessEnvironmentReader(log: log).claudeConfigFolder(of: reused) == nil)
        }
        #expect(log.events.count == 1)
    }
}
