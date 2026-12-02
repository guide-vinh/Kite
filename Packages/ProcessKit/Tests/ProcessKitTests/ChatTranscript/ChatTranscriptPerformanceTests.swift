import CoreKit
import Darwin
import Foundation
@testable import ProcessKit
import Testing

/// Opt-in chat transcript reader performance (`make perf-chat`, `KITE_PERF_TESTS=1`): generated 5 MB and 300 MB
/// invented transcripts. Budget (CHATVIEW design §7): the first delta of a 5 MB file in < 200 ms. Also reported:
/// full load, the 300 MB file (capped at 64 MB), resident memory, and one live burst of ~20 lines.
struct ChatTranscriptPerformanceTests {
    static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    static let smallBytes = 5 * 1024 * 1024
    static let hugeBytes = 300 * 1024 * 1024
    static let firstDeltaBudget = Duration.milliseconds(200)
    private static let logger = LoggerFactory(subsystem: "ProcessKitTests").logger(for: .processKit)

    struct Measurement {
        let firstDelta: Duration
        let fullLoad: Duration
        let items: Int
        let truncatedBeforeOffset: Int?
        let residentGrowth: Int
    }

    /// Opens `file` and waits for the full `reset` (the second one when the file is bigger than the tail).
    static func measureOpen(_ file: URL, bytes: Int) async throws -> Measurement {
        let reader = ClaudeChatTranscriptTail(logger: logger)
        let residentBefore = residentBytes()
        let start = ContinuousClock.now
        var firstDelta: Duration?
        var resets = 0
        var last = ChatTranscriptDelta()
        let expectedResets = bytes > ChatTranscriptLimits.initialTailBytes ? 2 : 1
        for await event in await reader.open(file) {
            guard case let .delta(delta) = event else {
                Issue.record("unexpected \(event)")
                break
            }
            firstDelta = firstDelta ?? (ContinuousClock.now - start)
            resets += delta.reset ? 1 : 0
            last = delta
            if resets == expectedResets {
                break
            }
        }
        let fullLoad = ContinuousClock.now - start
        let growth = residentBytes() - residentBefore
        await reader.close()
        return try Measurement(
            firstDelta: #require(firstDelta), fullLoad: fullLoad, items: last.inserted.count,
            truncatedBeforeOffset: last.truncatedBeforeOffset, residentGrowth: growth
        )
    }

    static func residentBytes() -> Int {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.resident_size) : 0
    }

    static func report(_ name: String, _ value: String) {
        // Test output for the perf log (`make perf-chat` greps it); not app logging.
        FileHandle.standardOutput.write(Data("KITE-CHAT-PERF \(name): \(value)\n".utf8))
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func aFiveMegabyteTranscriptShowsItsNewestItemsWithinBudget() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "five.jsonl")
        try ChatTranscriptFixtureWriter.write(file, bytes: Self.smallBytes)
        let result = try await Self.measureOpen(file, bytes: Self.smallBytes)
        Self.report("5MB first delta", "\(result.firstDelta)")
        Self.report("5MB full load", "\(result.fullLoad), \(result.items) items")
        Self.report("5MB resident growth", "\(result.residentGrowth / 1024) KiB")
        #expect(result.firstDelta < Self.firstDeltaBudget)
        #expect(result.truncatedBeforeOffset == nil)
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func aThreeHundredMegabyteTranscriptIsCapped() async throws {
        let folder = try TemporaryDirectory()
        defer { folder.remove() }
        let file = folder.url.appending(path: "huge.jsonl")
        try ChatTranscriptFixtureWriter.write(file, bytes: Self.hugeBytes)
        let result = try await Self.measureOpen(file, bytes: Self.hugeBytes)
        Self.report("300MB first delta", "\(result.firstDelta)")
        Self.report("300MB full load (last 64 MB)", "\(result.fullLoad), \(result.items) items")
        Self.report("300MB resident growth", "\(result.residentGrowth / 1024 / 1024) MiB")
        #expect(result.firstDelta < Self.firstDeltaBudget)
        let cut = try #require(result.truncatedBeforeOffset)
        #expect(cut >= Self.hugeBytes - ChatTranscriptLimits.chatTranscriptMaxBytes)
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func aLiveBurstOfTwentyLinesDecodesQuickly() throws {
        var state = ChatTranscriptState(inode: 0, start: 0)
        _ = state.append(Data(ChatTranscriptFixtureWriter.block(0).utf8))
        let burst = ChatTranscriptFixtureWriter.liveBurst(1)
        let lines = burst.split(separator: UInt8(ascii: "\n")).count
        var delta = ChatTranscriptDelta()
        let duration = ContinuousClock().measure {
            delta = state.append(burst)
        }
        Self.report("live burst", "\(lines) lines (\(burst.count / 1024) KiB) in \(duration), +\(delta.inserted.count)")
        #expect(!delta.inserted.isEmpty)
    }
}
