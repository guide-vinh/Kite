import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The time-driven Git views under a pinned `\.motionClock`: two captures far enough apart for the wall clock to move
/// each of them give the same pixels. On the wall clock (the old code, or `.live` here) they differ. The branch
/// button's system spinner needs no clock: in a capture it draws one still frame (`theSwitchSpinnerStandsStill`).
@MainActor
struct MotionClockRenderTests {
    enum Subject: CaseIterable, Sendable {
        case commitSpinner, progressBar
    }

    private static let windowSize = NSSize(width: 240, height: 60)
    /// Longer than the slide's ease and not a whole number of spinner turns (`Timing.commitSpinnerTurn`, 0.9 s).
    private static let gap: Duration = .milliseconds(350)
    private static let phase = 0.25
    private static let pinned = MotionClock.pinned(phase: phase)

    @ViewBuilder private func view(_ subject: Subject) -> some View {
        switch subject {
        case .commitSpinner: CommitSpinnerView()
        case .progressBar: BranchProgressBar()
        }
    }

    @Test(.tags(.rendering), .runsRendering, arguments: Subject.allCases)
    func aPinnedClockDrawsTheSameFrameTwice(_ subject: Subject) async throws {
        let (first, second) = try await twoCaptures(of: view(subject).environment(\.motionClock, Self.pinned))
        #expect(!first.isEmpty)
        #expect(first == second, "\(subject) moved between two captures")
    }

    /// The branch button while a switch takes long, on the wall clock: its `ProgressView` gives the same pixels twice.
    @Test(.tags(.rendering), .runsRendering) func theSwitchSpinnerStandsStill() async throws {
        let status = GitStatusFactory.status(head: .branch(name: "main", oid: "1a2b3c4d5e6f"))
        let line = try #require(SidebarBranchLine(state: .ready(GitStatusPresentation(status: status))))
        let (first, second) = try await twoCaptures(of: BranchButtonContent(line: line, isSwitching: true))
        #expect(!first.isEmpty)
        #expect(first == second)
    }

    private func twoCaptures(of view: some View) async throws -> ([RGBA], [RGBA]) {
        let content = view.padding().frame(width: Self.windowSize.width, height: Self.windowSize.height)
        let window = HostingWindowFactory.makeWindow(with: content, size: Self.windowSize, appearance: .aqua)
        defer { window.close() }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let first = PixelProbe.pixels(in: window)
        try await Task.sleep(for: Self.gap)
        return (first, PixelProbe.pixels(in: window))
    }

    @Test func theDefaultIsTheWallClock() {
        #expect(EnvironmentValues().motionClock == .live)
        #expect(MotionClock.live.isLive)
        #expect(MotionClock.live.pinnedPhase == nil)
    }

    @Test func onlyTheWallClockFollowsTheDate() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        let later = start.addingTimeInterval(Timing.commitSpinnerTurn / 4)
        let period = Timing.commitSpinnerTurn
        #expect(MotionClock.live.phase(at: start, period: period) != MotionClock.live.phase(at: later, period: period))
        #expect(Self.pinned.phase(at: start, period: period) == Self.phase)
        #expect(Self.pinned.phase(at: later, period: period) == Self.phase)
        #expect(Self.pinned.pinnedPhase == Self.phase)
    }
}
