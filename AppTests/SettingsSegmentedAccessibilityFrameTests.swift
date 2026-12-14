import AppKit
@testable import Kite
import Observation
import SwiftUI
import Testing

/// SEGAX (live run 48774083232, basics2r a14 S07): each radio button that assistive apps see in a Settings segmented
/// control covers its segment as drawn. The old stand-in, a native segmented picker with its own layout, put "Bar"
/// over the drawn "Underline", so a click on Bar's accessibility frame chose Underline.
///
/// As the live harness does, the test reads a radio button's frame through the accessibility API (screen coordinates)
/// and clicks it through the window's event path (`FirstClickProbe.click`): at its centre and just inside its leading
/// and trailing edges. Each click must pick the radio button's own option, so the frame lies on the drawn segment
/// from edge to edge. Titles of clearly unequal widths, the real cursor-shape titles among them. No pixels are read,
/// so the test blocks the gate (SEGAX2: a pixel version carried the rendering trait, was skipped by the gate's
/// blocking step and so passed on the defective code, control run 48780819164).
@MainActor
@Suite(.serialized)
struct SettingsSegmentedAccessibilityFrameTests {
    private static let size = NSSize(width: 420, height: 60)
    fileprivate nonisolated static let titleSets = [["Block", "Bar", "Underline"], ["A", "Bar", "Underline and more"]]
    /// How far inside a radio button's frame the edge clicks land (points): clear of the anti-aliased edge, far less
    /// than the tens of points the defect was off by.
    private static let edgeInset: CGFloat = 3
    /// How long a click may take to change the selection; a click that changes nothing fails after it.
    private static let clickTimeout: Duration = .seconds(1)

    @Observable
    fileprivate final class Model {
        var selection: Int

        init(selection: Int) {
            self.selection = selection
        }
    }

    private struct Harness: View {
        @Bindable var model: Model
        let titles: [String]

        var body: some View {
            SettingsSegmentedControl(
                selection: $model.selection, options: Array(titles.indices),
                title: { titles[$0] }, label: Text(verbatim: "Harness")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Every (title set, option) pair, the option being the one clicked.
    private nonisolated static var cases: [(titles: [String], target: Int)] {
        titleSets.flatMap { titles in titles.indices.map { (titles, $0) } }
    }

    @Test(arguments: Self.cases.indices)
    func aClickOnARadioButtonsFramePicksItsOption(caseIndex: Int) async throws {
        let (titles, target) = Self.cases[caseIndex]
        let other = (target + 1) % titles.count
        let model = Model(selection: other)
        let window = try await Self.window(for: model, titles: titles)
        defer { window.close() }
        let frame = try Self.radioFrame(named: titles[target], in: window)
        #expect(frame.width > Self.edgeInset * 2, "\(titles[target]): \(frame)")
        let points = [
            NSPoint(x: frame.midX, y: frame.midY),
            NSPoint(x: frame.minX + Self.edgeInset, y: frame.midY),
            NSPoint(x: frame.maxX - Self.edgeInset, y: frame.midY),
        ]
        for point in points {
            model.selection = other
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            try FirstClickProbe.click(at: point, in: window)
            _ = await Poll.until(timeout: Self.clickTimeout) { model.selection != other }
            #expect(
                model.selection == target,
                "\(titles): a click at \(point) in \(titles[target])'s frame \(frame) picked \(titles[model.selection])"
            )
        }
    }

    @Test func anAccessibilityPressOnARadioButtonPicksItsOption() async throws {
        let titles = Self.titleSets[0]
        let model = Model(selection: 0)
        let window = try await Self.window(for: model, titles: titles)
        defer { window.close() }
        let radio = try #require(Self.radios(in: window).first { $0.info.label == titles[1] }?.object)
        let press = NSSelectorFromString("accessibilityPerformPress") // What VoiceOver's VO-Space sends.
        #expect(radio.responds(to: press), "the radio button answers the press")
        _ = radio.perform(press)
        #expect(await Poll.until(timeout: Self.clickTimeout) { model.selection == 1 }, "\(model.selection)")
    }

    private static func window(for model: Model, titles: [String]) async throws -> NSWindow {
        let window = HostingWindowFactory.makeWindow(with: Harness(model: model, titles: titles), size: size)
        window.orderFront(nil)
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return window
    }

    private static func radios(in window: NSWindow) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
        AccessibilityNodeWalker.elements(in: window).filter { $0.info.role == NSAccessibility.Role.radioButton.rawValue }
    }

    /// The segment named `title`, in window coordinates (from the screen frame the accessibility API reports). Any
    /// role but static text, so the frame of whatever element assistive apps get for the segment is judged.
    private static func radioFrame(named title: String, in window: NSWindow) throws -> CGRect {
        let all = AccessibilityNodeWalker.nodes(in: window)
            .filter { $0.role != NSAccessibility.Role.staticText.rawValue }
        let segment = try #require(
            all.first { $0.label == title }, "elements: \(all.map { "\($0.role ?? "-") \($0.label)" })"
        )
        return window.convertFromScreen(segment.screenFrame)
    }
}
