import CoreGraphics
import Foundation
import LiveCheckCore

/// USAGE h4: the keyboard focus in the menu bar panel, under macOS keyboard navigation (hosted-pointer.sh turns it on).
///
///     tab-ring <label> (Tab until a ring is around the panel's item with that label, at most `tabLimit` times; passes
///         when all four sides of the ring show. GitHub-hosted runner only: it reads the whole screen)
///     tab-rows <n> (the panel has n session rows; each of n Tabs shows a whole ring around the next one, then n - 1
///         ⇧Tabs go back to the first, one row each)
extension Audit3Steps {
    private static let tabLimit = 8
    private static let settle: Duration = .milliseconds(400)

    func tabRing(_ label: String, verdict: inout EditorVerdict) async throws {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else {
            throw EditorCheckError.notFound("tab-ring runs on a GitHub-hosted runner only")
        }
        var best: Set<FocusRingSides.Side> = []
        for press in 0 ... Self.tabLimit {
            if press > 0 {
                try await gate.send(KeyStroke(.tab))
            }
            try await Waiter.pause(Self.settle)
            let sides = try await ringSides(label, "\(label), Tab \(press)")
            context.log("ring of \"\(label)\" after Tab \(press): \(Self.names(sides)); focus: \(describeFocus())")
            if sides.count > best.count {
                best = sides
            }
            if sides.count == FocusRingSides.Side.allCases.count {
                break
            }
        }
        verdict.expect(
            best.count == FocusRingSides.Side.allCases.count,
            "Tab shows a whole ring around \"\(label)\" (sides: \(Self.names(best)))"
        )
    }

    func tabRows(_ count: Int, verdict: inout EditorVerdict) async throws {
        guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else {
            throw EditorCheckError.notFound("tab-rows runs on a GitHub-hosted runner only")
        }
        let rows = attention.panelRows().map(\.element)
        guard rows.count == count else { throw EditorCheckError.notFound("\(count) panel rows (are: \(rows.count))") }
        try await Waiter.pause(Self.settle)
        let walk = rows.indices.map { ($0, KeyStroke(.tab)) }
            + rows.indices.dropLast().reversed().map { ($0, KeyStroke(.tab, .shift)) }
        for (index, stroke) in walk {
            try await gate.send(stroke)
            try await Waiter.pause(Self.settle)
            var ringed: [Int] = []
            for other in rows.indices {
                let sides = try await ringSides(of: rows[other], "row \(other) after \(stroke) to row \(index)")
                if sides.count == FocusRingSides.Side.allCases.count {
                    ringed.append(other)
                }
            }
            verdict.expect(ringed == [index], "one \(stroke) shows a whole ring around row \(index) (is: \(ringed))")
        }
    }

    private func ringSides(_ label: String, _ name: String) async throws -> Set<FocusRingSides.Side> {
        guard let panel = attention.menuBar.panel, let item = EditorAX.first(under: panel, { element in
            element.role == "AXButton" && EditorAX.names(element).contains { $0.contains(label) }
        }) else { throw EditorCheckError.notFound("the panel's item \"\(label)\"") }
        return try await ringSides(of: item, name)
    }

    private func ringSides(of item: AXElement, _ name: String) async throws -> Set<FocusRingSides.Side> {
        guard let panelFrame = attention.menuBar.panel.flatMap(EditorAX.frame), let itemFrame = EditorAX.frame(item)
        else { throw EditorCheckError.notFound("the frame of the panel's item (\(name))") }
        let url = context.evidence.nextScreenshotURL(checkID: context.currentCheckID)
        _ = try await context.tools.shell.run(context.tools.tool("screencapture"), ["-x", url.path])
        context.log("screenshot \(url.lastPathComponent): \(name)")
        let image = try PNGCodec.read(url)
        let scale = CGFloat(image.width) / CGDisplayBounds(CGMainDisplayID()).width
        let pixels = CGAffineTransform(scaleX: scale, y: scale)
        return FocusRingSides.shown(
            in: image, item: itemFrame.applying(pixels), container: panelFrame.applying(pixels), scale: scale
        )
    }

    private static func names(_ sides: Set<FocusRingSides.Side>) -> String {
        sides.isEmpty ? "none" : sides.map(\.rawValue).sorted().joined(separator: " ")
    }
}
