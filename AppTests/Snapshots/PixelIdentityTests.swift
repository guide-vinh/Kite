import AppKit
import Foundation
import Testing

/// Opt-in evidence (brief 28 round C, Medium pixel identity): compares every PNG of one render folder with the file of
/// the same name in another, on decoded pixels (`PixelDiff`), and writes one line per file to a report. Pass
/// `TEST_RUNNER_KITE_PIXEL_BASE=<folder>`, `TEST_RUNNER_KITE_PIXEL_OTHER=<folder>` and
/// `TEST_RUNNER_KITE_PIXEL_REPORT=<file>` to xcodebuild. A differing file also gets a mask
/// (`<report without extension>/masks/<name>`: the differing pixels in red). Without the variables the test is skipped.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct PixelIdentityTests {
    private nonisolated static let baseVariable = "KITE_PIXEL_BASE"
    private static let otherVariable = "KITE_PIXEL_OTHER"
    private static let reportVariable = "KITE_PIXEL_REPORT"

    nonisolated static var isEnabled: Bool {
        ProcessInfo.processInfo.environment[baseVariable] != nil
    }

    @Test(.enabled(if: isEnabled)) func compareRenderFolders() throws {
        let environment = ProcessInfo.processInfo.environment
        let base = try URL(filePath: #require(environment[Self.baseVariable]), directoryHint: .isDirectory)
        let other = try URL(filePath: #require(environment[Self.otherVariable]), directoryHint: .isDirectory)
        let report = try URL(filePath: #require(environment[Self.reportVariable]), directoryHint: .notDirectory)
        let masks = report.deletingPathExtension().appending(path: "masks", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: masks, withIntermediateDirectories: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: base.path(percentEncoded: false))
            .filter { $0.hasSuffix(".png") }
            .sorted()
        var lines: [String] = []
        var totals = (files: 0, identical: 0)
        for name in names {
            let result = PixelDiff.compare(base.appending(path: name), other.appending(path: name))
            lines.append(Self.line(name, result))
            totals.files += 1
            totals.identical += result.map { !$0.sizeMismatch && $0.differing == 0 } == true ? 1 : 0
            if let mask = result?.mask, let png = mask.representation(using: .png, properties: [:]) {
                try png.write(to: masks.appending(path: name))
            }
        }
        lines.append("files \(totals.files) pixel-identical \(totals.identical)")
        try lines.joined(separator: "\n").appending("\n").write(to: report, atomically: true, encoding: .utf8)
        #expect(totals.files > 0)
    }

    /// `<name> differing <n> above-noise <n> max-delta <n> bounds x,y wxh (of WxH)`, or why it was not compared.
    private static func line(_ name: String, _ result: PixelDiff.Result?) -> String {
        guard let result else {
            return "\(name) UNREADABLE-OR-MISSING"
        }
        guard !result.sizeMismatch else {
            return "\(name) SIZE-MISMATCH"
        }
        let size = "\(result.width)x\(result.height)"
        guard let bounds = result.bounds else {
            return "\(name) differing 0 (of \(size))"
        }
        return "\(name) differing \(result.differing) above-noise \(result.differingAboveNoise) "
            + "max-delta \(result.maxDelta) bounds \(Int(bounds.minX)),\(Int(bounds.minY)) "
            + "\(Int(bounds.width))x\(Int(bounds.height)) (of \(size))"
    }
}
