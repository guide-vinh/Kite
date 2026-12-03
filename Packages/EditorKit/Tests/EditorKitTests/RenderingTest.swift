import Foundation
import Testing

/// Tests whose verdict depends on rendered pixels or on the machine's display and fonts (a capture of a hosted
/// window or view, a pixel probe or diff, a contrast reading on a render, a layout audit of a rendered window,
/// terminal columns from live font metrics) carry both traits: `@Suite(.tags(.rendering), .runsRendering)` on a
/// suite where every test renders, `@Test(.tags(.rendering), .runsRendering)` on the rendering tests of a mixed
/// suite. They run by default, so `make test` runs everything. The blocking step of the gate (scripts/gate.sh) sets
/// `KITE_SKIP_RENDERING_TESTS=1` and skips them; its report step runs them once and never changes the verdict
/// (ADR 2026-12-03-rendering-tests-do-not-block-the-gate). `scripts/check-rendering-tags.sh` checks that every test
/// file using the pixel helpers carries the traits or is a reviewed exemption.
enum RenderingTest {
    static let skipVariable = "KITE_SKIP_RENDERING_TESTS"
    static let isSkipped = ProcessInfo.processInfo.environment[skipVariable] != nil
    static let skipComment: Comment = "rendering: skipped where KITE_SKIP_RENDERING_TESTS is set"
}

extension Tag {
    @Tag static var rendering: Self
}

extension Trait where Self == ConditionTrait {
    /// Disabled where `KITE_SKIP_RENDERING_TESTS` is set (the gate's blocking step), enabled everywhere else.
    static var runsRendering: Self {
        .disabled(if: RenderingTest.isSkipped, RenderingTest.skipComment)
    }
}
