import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.imagelink (IMGLINK, ADR 2026-12-05 terminal-image-links-in-tabs-mode): editor-sample, one terminal. The shell
/// fills its screen with stripes.png's absolute path; a ⌘-click on it opens the panel's Image Viewer in Split mode and,
/// after ⌃⌘T, the image preview as the active editor tab in Tabs mode (the terminal tab stays). Then the terminal's
/// chip is pressed, the screen filled with `Sample.swift:1`, and a ⌘-click opens Sample.swift as the active tab.
/// Ends in Split mode. The click lands on a path line because every visible line holds one; in background mode it
/// goes through the copy's hook to the view under the point (`InputGate.clickThroughHook`), otherwise it is posted
/// to the copy's PID.
struct TermTabImageLinkCheck: Check {
    let id = "TT.imagelink"

    func run(_ context: CheckContext) async throws -> CheckOutcome {
        let driver = TermTabDriver(context: context)
        return try await driver.terminal.session(cleanup: {
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref)
            await driver.l2.t43.finishClean()
        }, { verdict in
            await driver.l2.t43.deletePref(TermTabLabels.layoutModePref) // Start in Split mode.
            try await driver.terminal.openKite([FixtureContents.editorSample])
            try await fill(driver, with: "\"$PWD/\(FixtureContents.stripesFile)\"", marker: FixtureContents.stripesFile)
            try await clickLink(driver)
            let viewer = try await Waiter.until(timeout: Timing.termTabMoveWait) { panelViewer(driver) != nil }
            verdict.require(viewer, "Split: the click opens the panel's Image Viewer", seen: viewer ? "shown" : "none")
            _ = await driver.context.screenshot()
            try await driver.pressMove()
            let up = try await driver.waitForPlacement(top: 1, panel: 0)
            verdict.require(up, "⌃⌘T shows the terminal as an editor tab", seen: driver.placement())
            guard up else { return }
            try await tabsImage(driver, &verdict)
            try await tabsFile(driver, &verdict)
            _ = try driver.pressButton(TermTabLabels.moveToPanelAction, inEditorStrip: true)
            let inPanel = try await driver.waitForPlacement(top: 0, panel: 1)
            verdict.require(inPanel, "the strip's button ends in Split mode", seen: driver.placement())
        })
    }

    /// Tabs mode: the click opens stripes.png as the active editor tab with its preview; the terminal tab stays.
    @MainActor
    private func tabsImage(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        _ = try await driver.workspace.waitForTerminal()
        // The taller editor-area terminal shows fewer lines than rows after the move: filled again.
        try await fill(driver, with: "\"$PWD/\(FixtureContents.stripesFile)\"", marker: FixtureContents.stripesFile)
        try await clickLink(driver)
        let shown = try await Waiter.until(timeout: Timing.termTabMoveWait) { previewInfo(driver) != nil }
        verdict.require(
            shown, "Tabs: the click shows stripes.png in the image preview (its bar says \(Self.pixelSize))",
            seen: previewInfo(driver) ?? "no preview bar"
        )
        let active = selectedChip(driver)
        verdict.require(
            active?.contains(FixtureContents.stripesFile) == true, "stripes.png is the active editor tab",
            seen: active ?? "no selected chip"
        )
        verdict.require(
            driver.editorTerminalTabs().count == 1, "the terminal tab stays in the strip", seen: driver.placement()
        )
        _ = await driver.context.screenshot()
    }

    /// Tabs mode, a file link: the terminal's chip pressed, then a ⌘-click on `Sample.swift:1` opens Sample.swift.
    @MainActor
    private func tabsFile(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        guard let chip = driver.editorTerminalTabs().first else {
            verdict.require(false, "the terminal's chip is in the strip", seen: driver.placement())
            return
        }
        try driver.context.gate.press(chip)
        guard try await driver.workspace.waitForTerminal() else {
            verdict.require(false, "pressing its chip shows the terminal", seen: "no terminal text area")
            return
        }
        let sample = Self.sampleFile
        try await fill(driver, with: "\(sample):1", marker: "\(sample):1")
        try await clickLink(driver)
        let opened = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            selectedChip(driver)?.contains(sample) == true && editorShown(driver)
        }
        verdict.require(
            opened, "Tabs: the click on \(sample):1 opens \(sample) as the active tab with its text",
            seen: selectedChip(driver) ?? "no selected chip"
        )
        _ = await driver.context.screenshot()
    }

    /// Clears the terminal and prints `argument` on more lines than it has rows; waits until they show.
    @MainActor
    private func fill(_ driver: TermTabDriver, with argument: String, marker: String) async throws {
        let count = Self.fillLines
        try await driver.workspace.run("clear; for i in $(seq \(count)); do printf '%s\\n' \(argument); done")
        let filled = try await driver.workspace.waitForText {
            $0.components(separatedBy: marker).count > Self.shownLinesNeeded
        }
        driver.context.log("terminal filled with link lines: \(filled)")
    }

    /// A ⌘-click near the leading edge of the terminal, halfway down: on a link line (every line holds one).
    @MainActor
    private func clickLink(_ driver: TermTabDriver) async throws {
        guard let window = driver.workspace.frontWindow, let area = driver.workspace.terminal(in: window),
              let frame = TerminalAX.frame(of: area)
        else { throw V1CheckError.notFound("the terminal's frame") }
        let point = CGPoint(x: frame.minX + Self.clickInset, y: frame.midY)
        if driver.context.gate.mode == .background {
            try await driver.context.gate.clickThroughHook(at: point, modifiers: [.command])
        } else {
            try await driver.context.gate.click(at: point, modifiers: [.command])
        }
    }

    @MainActor
    private func panelViewer(_ driver: TermTabDriver) -> AXElement? {
        driver.workspace.frontWindow.flatMap { EditorAX.named(Self.viewerLabel, under: $0) }
    }

    /// The image preview bar's text naming stripes.png's size, or `nil` while no preview shows it.
    @MainActor
    private func previewInfo(_ driver: TermTabDriver) -> String? {
        guard let window = driver.workspace.frontWindow else { return nil }
        return TerminalAX.texts(under: window).first {
            EditorImageText.showsPixelSize($0, width: Self.stripesSize.width, height: Self.stripesSize.height)
        }
    }

    @MainActor
    private func editorShown(_ driver: TermTabDriver) -> Bool {
        driver.workspace.frontWindow.flatMap {
            AXSearch.first(AXQuery(role: kAXTextAreaRole, label: EditorLabels.editorTextArea), under: $0)
        } != nil
    }

    /// The label of the editor strip's selected chip (a file or terminal tab), or `nil`.
    @MainActor
    private func selectedChip(_ driver: TermTabDriver) -> String? {
        guard let window = driver.workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        else { return nil }
        let selected = AXSearch.all(AXQuery(), under: strip).first { $0.bool(kAXSelectedAttribute) == true }
        return selected.map { TerminalAX.ownTexts($0).compactMap(\.self).joined(separator: " ") }
    }

    /// stripes.png's size in pixels (the Z check's), as the preview bar says it.
    private static let stripesSize = (width: 640, height: 400)
    private static let pixelSize = "\(stripesSize.width) × \(stripesSize.height) pixels"
    /// The editor-sample's Swift file.
    private static let sampleFile = "Sample.swift"
    /// The terminal image viewer's label (`terminal.imageViewer.label`).
    private static let viewerLabel = "Image Viewer"
    /// More lines than any terminal of the copy has rows, so every visible line holds a link.
    private static let fillLines = 200
    /// Lines that must show before the click (the screen is full of them).
    private static let shownLinesNeeded = 5
    /// Points from the terminal's leading edge to the click: past the padding, inside the path.
    private static let clickInset: CGFloat = 40
}
