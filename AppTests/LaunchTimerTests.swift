import Foundation
@testable import Kite
import os
import Testing

@MainActor
struct LaunchTimerTests {
    private nonisolated static let logger = Logger(subsystem: "kite.tests", category: "LaunchTimerTests")
    private nonisolated static let start = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func elapsedIsTheTimeFromProcessStartToTheFirstWindow() throws {
        let timer = LaunchTimer(
            logger: Self.logger,
            processStart: { Self.start },
            now: { Self.start.addingTimeInterval(0.4375) }
        )
        let elapsed = try #require(timer.recordFirstWindow())
        #expect(elapsed == .milliseconds(437.5))
        #expect(elapsed.inMilliseconds == 437.5)
    }

    @Test func recordsOnlyOncePerProcess() {
        let timer = LaunchTimer(logger: Self.logger, processStart: { Self.start }, now: { Self.start })
        #expect(timer.recordFirstWindow() == .zero)
        #expect(timer.recordFirstWindow() == nil)
    }

    @Test func unreadableStartTimeRecordsNothing() {
        let timer = LaunchTimer(logger: Self.logger, processStart: { nil }, now: { Self.start })
        #expect(timer.recordFirstWindow() == nil)
    }

    @Test func clockGoingBackwardsGivesZero() {
        #expect(LaunchTimer.elapsed(from: Self.start, to: Self.start.addingTimeInterval(-1)) == .zero)
    }

    @Test func kernelStartTimeOfThisProcessIsInThePastAndRecent() throws {
        let start = try #require(LaunchTimer.processStartDate(pid: getpid()))
        let now = Date()
        #expect(start <= now)
        #expect(now.timeIntervalSince(start) < 24 * 60 * 60, "the test process started within the last day")
    }

    @Test func unknownProcessHasNoStartTime() {
        #expect(LaunchTimer.processStartDate(pid: -1) == nil)
    }
}
