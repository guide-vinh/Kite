import CoreGraphics
import Foundation
import LiveCheckCore

/// SP.edge (SPLIT): editor-sample with Sample.swift and README.md open, unsplit. The real pointer drags README.md's
/// chip to the editor area's right edge (`SplitPanes.edgeDropPoint`, below the tab band), hovers
/// `Timing.splitEdgeHover` (the window captured then: the drop highlight) and lets go: README.md in the right band.
/// Then that chip onto the left band's Sample.swift chip (the slot after it): one band again. Each drag runs only while
/// the person has been idle (`SplitDriver.drag`); otherwise NOT RUN with the reason (always in `--mode background`).
struct SplitEdgeCheck: Check {
    let id = "SP.edge"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let editor = EditorDriver(context: context)
        let driver = SplitDriver(editor: editor)
        var refused: String?
        let outcome = try await editor.session(
            [SplitDriver.project], restore: EditorFixtures(context: context).restoreEditorSample,
            cleanup: { try await driver.join() }
        ) { verdict in
            let missing = try await driver.setUp()
            await driver.record("setup")
            guard verdict.expect(missing == nil, "setup: \(missing ?? "one band, both files") — \(driver.readout())")
            else { return }
            refused = try await dropAtRightEdge(driver, &verdict)
            guard refused == nil, verdict.failed.isEmpty else { return }
            refused = try await dragBackLeft(driver, &verdict)
        }
        return refused.map { .notRun("pointer drag not allowed: \($0)") } ?? outcome
    }

    /// README.md's chip to the right edge, a hover with a capture, the release. Returns the refusal, if any.
    private func dropAtRightEdge(_ driver: SplitDriver, _ verdict: inout EditorVerdict) async throws -> String? {
        guard let band = driver.bands().first, let bandFrame = EditorAX.frame(band),
              let chip = driver.chips(in: band).first(where: { $0.name == SplitDriver.right })?.frame,
              let bottom = driver.contentBottom(),
              let end = SplitPanes.edgeDropPoint(band: bandFrame, contentBottom: bottom)
        else {
            verdict.expect(false, "README.md's chip and room below the band — \(driver.readout())")
            return nil
        }
        driver.context
            .log("edge drop: band \(EditorGeometry.describe(bandFrame)), content bottom \(bottom), end \(end)")
        let context = driver.context
        let refusal = try await driver.drag(
            from: CGPoint(x: chip.midX, y: chip.midY), to: end, hover: Timing.splitEdgeHover
        ) {
            let shot = await context.screenshot(windowTitle: driver.editor.projectWindow(SplitDriver.project)?.title)
            context.log("hovering the right edge, screenshot: \(shot.url?.path ?? "none") \(shot.note ?? "")")
        }
        if let refusal {
            return refusal
        }
        let split = try await driver.wait { driver.isSplit() }
        await driver.record("dropped at the right edge")
        verdict.expect(split, "dropped at the right edge: README.md in the right band — \(driver.readout())")
        return nil
    }

    /// README.md's chip from the right band onto the left band, after Sample.swift's chip. Returns the refusal.
    private func dragBackLeft(_ driver: SplitDriver, _ verdict: inout EditorVerdict) async throws -> String? {
        let bands = driver.bands()
        guard bands.count == 2,
              let target = driver.chips(in: bands[0]).first(where: { $0.name == SplitDriver.left })?.frame,
              let chip = driver.chips(in: bands[1]).first(where: { $0.name == SplitDriver.right })?.frame
        else {
            verdict.expect(false, "two bands with Sample.swift left and README.md right — \(driver.readout())")
            return nil
        }
        let end = CGPoint(x: target.maxX - Limits.dtPointerDropInset, y: target.midY)
        if let refusal = try await driver.drag(from: CGPoint(x: chip.midX, y: chip.midY), to: end) {
            return refusal
        }
        let joined = try await driver.wait { driver.isJoined() }
        await driver.record("dragged back onto the left band")
        verdict.expect(joined, "dragged onto the left band: one band with both files — \(driver.readout())")
        return nil
    }
}
