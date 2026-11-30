import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in timing evidence (`KITE_PERF_TESTS=1`; not part of `make test`) for ADR 2026-11-30
/// project-rail-shows-the-project-icon: the rail's first draw (window built, laid out and displayed) with six projects,
/// without an icon store (the initials, as before icons) and with every icon already decoded (the most image drawing
/// the rail does). Writes the medians to `KITE_TIMING_OUT` when set.
@MainActor
struct ProjectRailIconTimingTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    private static let rounds = 30

    private static func firstDraw(icons: ProjectIconStore?, fixture: ProjectRailFixture) -> Duration {
        let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
            .frame(width: fixture.rail.railWidth(at: .medium))
            .environment(\.projectIcons, icons)
        let start = ContinuousClock.now
        let window = HostingWindowFactory.makeWindow(with: rail, size: NSSize(width: 212, height: 460))
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        let elapsed = ContinuousClock.now - start
        window.close()
        return elapsed
    }

    private static func median(_ samples: [Duration]) -> Duration {
        samples.sorted()[samples.count / 2]
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run")) func firstDrawWithAndWithoutIcons() async throws {
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        let icons = await ProjectIconRenderFixture.store()
        _ = Self.firstDraw(icons: nil, fixture: fixture) // Warm-up: the first window pays for loading SwiftUI's code.
        var without: [Duration] = []
        var with: [Duration] = []
        for _ in 0 ..< Self.rounds {
            without.append(Self.firstDraw(icons: nil, fixture: fixture))
            with.append(Self.firstDraw(icons: icons, fixture: fixture))
        }
        fixture.stop()
        let report = "rail first draw, median of \(Self.rounds): initials only \(Self.median(without)), "
            + "with icons \(Self.median(with))\n"
        if let path = ProcessInfo.processInfo.environment["KITE_TIMING_OUT"] {
            try Data(report.utf8).write(to: URL(filePath: path))
        }
        #expect(Self.median(with) < .milliseconds(250))
    }
}
