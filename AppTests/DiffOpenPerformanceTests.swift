import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Opening the largest diff git returns must not block the main thread: while it loads, a main-actor heartbeat keeps
/// running, and the longest gap between beats is the number the brief asks for.
@MainActor
struct DiffOpenPerformanceTests {
    /// Generous for a shared Debug test host; the view work alone measures a few ms (see the report).
    private static let longestAllowedGap: Duration = .milliseconds(100)
    private static let beat: Duration = .milliseconds(1)

    @Test(.tags(.timingBudget), .runsTimingBudget) func openingTwentyThousandLinesKeepsTheMainThreadFree() async {
        let service = FakeGitDiffService()
        await service.setResult(.success(DiffSample.modified(DiffSample.hunks(lines: 20000))))
        await service.setSizes(GitDiffSizes(old: 1000, new: 1000))
        let loader = DiffTabLoader(diff: service, text: FakeTextFileService(), repository: URL(filePath: "/p"))
        let model = DiffTabViewModel(
            key: DiffTabKey(path: GitRepositoryPath("a.swift"), side: .unstaged),
            url: URL(filePath: "/p/a.swift"), loader: loader
        )
        let clock = ContinuousClock()
        let heartbeat = Task { @MainActor in
            var longest = Duration.zero
            var last = clock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.beat) // `try?`: cancelled only at the end of the test.
                let now = clock.now
                longest = max(longest, now - last)
                last = now
            }
            return longest
        }
        let start = clock.now
        await model.reload()
        let total = clock.now - start
        heartbeat.cancel()
        let longest = await heartbeat.value
        #expect(model.content.document?.unified.rows.count ?? 0 > 20000)
        Swift.print("diff open: 20000 lines, total \(total), longest main-thread gap \(longest)")
        #expect(longest < Self.longestAllowedGap)
    }
}
