import AppKit
@testable import Kite
import Observation
import SwiftUI
import Testing

/// SEGAX (live run 48774083232, basics2r a14 S07): each radio button that assistive apps see in a Settings segmented
/// control covers its segment as drawn. The old stand-in, a native segmented picker with its own layout, put "Bar"
/// over the drawn "Underline", so a click on Bar's accessibility frame chose Underline.
///
/// As the live harness does, the test reads each radio button's frame through the accessibility API (screen
/// coordinates, compared in window coordinates) and checks that every edge lies within `edgeTolerance` of the drawn
/// segment's edge. The drawn frames come from the track's layout rule (`SettingsSegmentDrawnFrames`), not from the
/// fix's own path, so the same test judges the code without the fix. Titles of clearly unequal widths, the real
/// cursor-shape titles among them, with each option selected in turn (the selected item is bolder, so wider). No
/// pixels are read and no rendering trait is set, so the test blocks the gate (SEGAX2: a pixel version was skipped by
/// the gate's blocking step and so passed on the defective code, control run 48780819164; a click version never
/// reached the items on either code, runs 49209386169 and 49209390638).
@MainActor
@Suite(.serialized)
struct SettingsSegmentedAccessibilityFrameTests {
    private static let size = NSSize(width: 420, height: 60)
    fileprivate nonisolated static let titleSets = [["Block", "Bar", "Underline"], ["A", "Bar", "Underline and more"]]
    /// How far (points) an accessibility frame's edge may lie from its drawn segment's edge: room for pixel rounding
    /// of the text widths and the centred track, far less than the tens of points the defect was off by.
    private static let edgeTolerance: CGFloat = 2
    /// How long an accessibility press may take to change the selection.
    private static let pressTimeout: Duration = .seconds(1)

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

    /// Every (title set, selected option) pair.
    private nonisolated static var cases: [(titles: [String], selected: Int)] {
        titleSets.flatMap { titles in titles.indices.map { (titles, $0) } }
    }

    @Test(arguments: Self.cases.indices)
    func eachRadioButtonsFrameIsItsDrawnSegment(caseIndex: Int) async throws {
        let (titles, selected) = Self.cases[caseIndex]
        let window = try await Self.window(for: Model(selection: selected), titles: titles)
        defer { window.close() }
        let drawn = try SettingsSegmentDrawnFrames.frames(
            titles: titles, selected: selected, centredIn: window.contentLayoutRect,
            scale: EnvironmentValues().uiScale, backingScale: window.backingScaleFactor
        )
        let (frames, elements) = Self.radioFrames(named: titles, in: window)
        let report = titles.indices.map { index in
            "\(titles[index]): accessibility \(frames[index].map { "\($0)" } ?? "none"), drawn \(drawn[index])"
        }
        let context = "\(titles[selected]) selected; \(report.joined(separator: "; ")); elements: \(elements)"
        for index in titles.indices {
            #expect(frames[index].map { Self.edgesMatch($0, drawn[index]) } == true, "\(titles[index]) - \(context)")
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
        #expect(await Poll.until(timeout: Self.pressTimeout) { model.selection == 1 }, "\(model.selection)")
    }

    private static func window(for model: Model, titles: [String]) async throws -> NSWindow {
        let window = HostingWindowFactory.makeWindow(with: Harness(model: model, titles: titles), size: size)
        window.orderFront(nil)
        LayoutElementCollector.enableAccessibility()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        return window
    }

    private static func radios(in window: NSWindow) -> [(object: NSObject, info: AccessibilityNodeInfo)] {
        AccessibilityNodeWalker.elements(in: window)
            .filter { $0.info.role == NSAccessibility.Role.radioButton.rawValue }
    }

    /// The frame of each segment named by `titles`, in window coordinates (from the screen frame the accessibility API
    /// reports), `nil` where none is found; and every element's role and label, for the failure message. Any role but
    /// static text, so the frame of whatever element assistive apps get for the segment is judged.
    private static func radioFrames(named titles: [String], in window: NSWindow) -> ([CGRect?], [String]) {
        let all = AccessibilityNodeWalker.nodes(in: window)
            .filter { $0.role != NSAccessibility.Role.staticText.rawValue }
        let frames = titles.map { title in
            all.first { $0.label == title }.map { window.convertFromScreen($0.screenFrame) }
        }
        return (frames, all.map { "\($0.role ?? "-") \($0.label)" })
    }

    /// Whether every edge of `frame` lies within `edgeTolerance` of the same edge of `drawn`.
    private static func edgesMatch(_ frame: CGRect, _ drawn: CGRect) -> Bool {
        [(frame.minX, drawn.minX), (frame.maxX, drawn.maxX), (frame.minY, drawn.minY), (frame.maxY, drawn.maxY)]
            .allSatisfy { abs($0.0 - $0.1) <= edgeTolerance }
    }
}
