import ApplicationServices
import Foundation
import LiveCheckCore

/// Z — Image viewer, editor-sample/stripes.png. Drives: the tree row selected by AX, the bar's Zoom In, Zoom Out,
/// Actual Size and Zoom to Fit buttons by AXPress. Asserts: the "Image preview" group with value stripes.png, the
/// info "640 × 400 pixels", the zoom percentage rising, falling, 100% at Actual Size and back to the fitted value
/// with Zoom to Fit disabled, no editor text area in the window and File > Save disabled (view only). How well the
/// image fits the frame is judged on the screenshot by a person.
struct EditorImageViewerCheck: Check {
    let id = "Z"
    static let actualPercent = 100
    static let pixelSize = (width: 640, height: 400)

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = EditorDriver(context: context)
        let project = FixtureContents.editorSample
        return try await driver.session([project], restore: EditorFixtures(context: context).restoreEditorSample) {
            verdict in
            try await driver.openFile(FixtureContents.stripesFile, in: project)
            let shown = try await Waiter.until(timeout: EditorTiming.fileOpenWait) { viewer(driver, project) != nil }
            verdict.expect(
                shown && viewer(driver, project)?.valueText == FixtureContents.stripesFile,
                "stripes.png opened in the image tab (\(EditorLabels.imagePreview), value "
                    + "\(viewer(driver, project)?.valueText ?? "none"))"
            )
            guard shown else { return }
            info(driver, project, &verdict)
            try await zoom(driver, project, &verdict)
            verdict.expect(
                driver.editor(in: project) == nil,
                "no editor text area in the window: the image is not editable"
            )
            let save = try driver.isEnabled([EditorLabels.fileMenu, EditorLabels.save])
            verdict.expect(!save, "File > Save disabled for the image")
            try await driver.screenshot("stripes.png fitted")
            verdict.needsPerson("the striped image fits the frame (drawing): see the screenshot")
        }
    }

    func viewer(_ driver: EditorDriver, _ project: String) -> AXElement? {
        driver.projectWindow(project).flatMap { EditorAX.named(EditorLabels.imagePreview, under: $0) }
    }

    private func info(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) {
        let text = viewer(driver, project).flatMap { group in
            EditorAX.first(under: group) { element in
                EditorAX.names(element).contains {
                    EditorImageText.showsPixelSize($0, width: Self.pixelSize.width, height: Self.pixelSize.height)
                }
            }
        }
        verdict.expect(
            text != nil,
            "the bar says \(Self.pixelSize.width) × \(Self.pixelSize.height) pixels "
                + "(\(text.flatMap { EditorAX.names($0).first } ?? "not found"))"
        )
    }

    /// The bar's zoom percentage.
    private func percent(_ driver: EditorDriver, _ project: String) -> Int? {
        guard let group = viewer(driver, project) else { return nil }
        for element in EditorAX.all(under: group, { $0.role == kAXStaticTextRole }) {
            if let value = EditorAX.names(element).compactMap(EditorImageText.percent).first {
                return value
            }
        }
        return nil
    }

    private func button(_ label: String, _ driver: EditorDriver, _ project: String) throws -> AXElement {
        guard let group = viewer(driver, project),
              let button = EditorAX.named(label, roles: [kAXButtonRole], under: group)
        else { throw EditorCheckError.notFound("image bar button \(label)") }
        return button
    }

    /// Presses `label` and waits until the percentage satisfies `wanted`; the new percentage.
    private func press(_ label: String, _ driver: EditorDriver, _ project: String, until wanted: (Int) -> Bool)
        async throws -> Int?
    {
        try driver.gate.press(button(label, driver, project))
        _ = try await Waiter.until(timeout: EditorTiming.uiWait) { percent(driver, project).map(wanted) ?? false }
        return percent(driver, project)
    }

    private func zoom(_ driver: EditorDriver, _ project: String, _ verdict: inout EditorVerdict) async throws {
        guard let fit = percent(driver, project) else {
            verdict.expect(false, "the bar shows a zoom percentage")
            return
        }
        let bigger = try await press(EditorLabels.zoomIn, driver, project) { $0 > fit }
        verdict.expect((bigger ?? 0) > fit, "Zoom In: \(fit)% → \(bigger.map(String.init) ?? "?")%")
        let start = bigger ?? fit
        let smaller = try await press(EditorLabels.zoomOut, driver, project) { $0 < start }
        verdict.expect((smaller ?? Int.max) < start, "Zoom Out: \(start)% → \(smaller.map(String.init) ?? "?")%")
        let actual = try await press(EditorLabels.actualSize, driver, project) { $0 == Self.actualPercent }
        verdict.expect(actual == Self.actualPercent, "Actual Size (1:1): \(actual.map(String.init) ?? "?")%")
        let fitted = try await press(EditorLabels.zoomToFit, driver, project) { $0 == fit }
        verdict.expect(fitted == fit, "Zoom to Fit: back to \(fitted.map(String.init) ?? "?")% (fitted \(fit)%)")
        let fitButton = try button(EditorLabels.zoomToFit, driver, project)
        verdict.expect(fitButton.isEnabled == false, "Zoom to Fit disabled while fitted")
    }
}
