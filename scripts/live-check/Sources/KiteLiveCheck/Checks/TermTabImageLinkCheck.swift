import ApplicationServices
import Foundation
import LiveCheckCore

/// TT.imagelink (IMGLINK, ADR 2026-12-05 terminal-image-links-in-tabs-mode): editor-sample, one terminal. Split mode: a
/// ⌘-click on stripes.png's printed path opens the panel's Image Viewer. Tabs mode (⌃⌘T): the terminal prints a second
/// image's path, then stripes.png's; a ⌘-click opens the Image Viewer as the active editor tab ("2 of 2", the pixel
/// bar), Previous Image steps to the other image ("1 of 2"), Close Image Viewer closes the tab. A ⌘-click on
/// `Sample.swift:1` opens Sample.swift. A new terminal's Open Last Image (⌥⌘I) shows the "no image" message in the
/// viewer tab. Ends in Split mode. The lines near the top hold the link. In background mode the
/// click goes through the copy's hook to the view under the point (`InputGate.clickThroughHook`); otherwise it is a
/// real ⌘-click with the pointer (`InputGate.pointerClick`, the idle window and the hosted runner).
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
            try await fill(driver, with: Self.stripesPath, marker: FixtureContents.stripesFile)
            try await clickLink(driver)
            let viewer = try await Waiter.until(timeout: Timing.termTabMoveWait) { named(driver, Self.viewer) != nil }
            verdict.require(viewer, "Split: the click opens the panel's Image Viewer", seen: viewer ? "shown" : "none")
            _ = await driver.context.screenshot()
            try await driver.pressMove()
            let up = try await driver.waitForPlacement(top: 1, panel: 0)
            verdict.require(up, "⌃⌘T shows the terminal as an editor tab", seen: driver.placement())
            guard up else { return }
            try await tabsImage(driver, &verdict)
            try await tabsFile(driver, &verdict)
            try await tabsNoImage(driver, &verdict)
            _ = try driver.pressButton(TermTabLabels.moveToPanelAction, inEditorStrip: true)
            let inPanel = try await driver.waitForPlacement(top: 0, panel: 2)
            verdict.require(inPanel, "the strip's button ends in Split mode", seen: driver.placement())
        })
    }

    /// Tabs mode: the click opens the viewer tab on stripes.png (2 of 2); Previous steps; Close closes the tab.
    @MainActor
    private func tabsImage(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        _ = try await driver.workspace.waitForTerminal()
        // The taller editor-area terminal shows fewer lines than rows after the move: filled again, after the other
        // image's path, so the viewer has two printed images to step through.
        let other = "cp \(FixtureContents.stripesFile) \(Self.otherPath); printf '%s\\n' \(Self.otherPath); "
        try await fill(driver, with: Self.stripesPath, marker: FixtureContents.stripesFile, first: other)
        try await clickLink(driver)
        let shown = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            text(driver, Self.pixelSize) != nil && text(driver, Self.position(2)) != nil
        }
        verdict.require(
            shown, "Tabs: the click shows stripes.png in the Image Viewer tab (\(Self.pixelSize), \(Self.position(2)))",
            seen: [text(driver, Self.pixelSize), text(driver, Self.position(2))].map { $0 ?? "-" }
                .joined(separator: ", ")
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
        try await stepAndClose(driver, &verdict)
    }

    /// Previous Image shows the other printed image (1 of 2, the chip follows); Close Image Viewer closes the tab.
    @MainActor
    private func stepAndClose(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        _ = try driver.pressButton(Self.previous)
        let stepped = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            text(driver, Self.position(1)) != nil && selectedChip(driver)?.contains(Self.otherName) == true
        }
        verdict.require(
            stepped, "Previous Image steps to \(Self.otherName) (\(Self.position(1)))",
            seen: selectedChip(driver) ?? "no selected chip"
        )
        _ = await driver.context.screenshot()
        _ = try driver.pressButton(Self.close)
        let closed = try await Waiter.until(timeout: Timing.termTabMoveWait) {
            named(driver, Self.viewer) == nil
                && driver.workspace.frontWindow.flatMap { driver.workspace.terminal(in: $0) } != nil
        }
        verdict.require(
            closed, "Close Image Viewer closes its tab; the terminal shows", seen: selectedChip(driver) ?? "-"
        )
    }

    /// Tabs mode, a file link: a ⌘-click on `Sample.swift:1` opens Sample.swift as the active tab with its text.
    @MainActor
    private func tabsFile(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        let sample = Self.sampleFile
        try await fill(driver, with: "\(sample):1", marker: "\(sample):1")
        _ = await driver.context.screenshot() // The filled terminal, for a click that opens nothing.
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

    /// Tabs mode: a new terminal (⌘T, nothing printed) and Open Last Image (⌥⌘I): the viewer tab says there is none.
    @MainActor
    private func tabsNoImage(_ driver: TermTabDriver, _ verdict: inout TerminalVerdict) async throws {
        try await driver.context.gate.send(KeyStroke(.t, [.command]))
        let two = try await driver.waitForPlacement(top: 2, panel: 0)
        verdict.require(two, "⌘T opens a second terminal tab in the strip", seen: driver.placement())
        try await driver.workspace.focusTerminal()
        try await driver.context.gate.send(KeyStroke(.i, [.option, .command]))
        let message = try await Waiter.until(timeout: Timing.termTabMoveWait) { text(driver, Self.noImages) != nil }
        verdict.require(
            message && selectedChip(driver)?.contains(Self.viewer) == true,
            "Open Last Image with no image printed shows \"\(Self.noImages)\" in the Image Viewer tab",
            seen: selectedChip(driver) ?? "no selected chip"
        )
        _ = await driver.context.screenshot()
    }

    /// Clears the terminal, runs `first`, then prints `argument` on more lines than it has rows; waits until they show.
    @MainActor
    private func fill(_ driver: TermTabDriver, with argument: String, marker: String, first: String = "") async throws {
        let count = Self.fillLines
        try await driver.workspace.run("clear; \(first)for i in $(seq \(count)); do printf '%s\\n' \(argument); done")
        let filled = try await driver.workspace.waitForText {
            $0.components(separatedBy: marker).count > Self.shownLinesNeeded
        }
        driver.context.log("terminal filled with link lines: \(filled)")
    }

    /// A ⌘-click near the terminal's top leading corner, a few rows down: on a link line. Not halfway down: after a
    /// resize the shown lines may end above the middle (hosted run 47501051729).
    @MainActor
    private func clickLink(_ driver: TermTabDriver) async throws {
        guard let window = driver.workspace.frontWindow, let area = driver.workspace.terminal(in: window),
              let frame = TerminalAX.frame(of: area)
        else { throw V1CheckError.notFound("the terminal's frame") }
        let point = CGPoint(x: frame.minX + Self.clickInset, y: frame.minY + Self.clickTopInset)
        if driver.context.gate.mode == .background {
            try await driver.context.gate.clickThroughHook(at: point, modifiers: [.command])
        } else {
            try await driver.context.gate.pointerClick(at: point, modifiers: [.command])
        }
    }

    @MainActor
    private func named(_ driver: TermTabDriver, _ label: String) -> AXElement? {
        driver.workspace.frontWindow.flatMap { EditorAX.named(label, under: $0) }
    }

    /// The first text in the window that contains `part`, or `nil`.
    @MainActor
    private func text(_ driver: TermTabDriver, _ part: String) -> String? {
        driver.workspace.frontWindow.flatMap { TerminalAX.texts(under: $0).first { $0.contains(part) } }
    }

    @MainActor
    private func editorShown(_ driver: TermTabDriver) -> Bool {
        driver.workspace.frontWindow.flatMap {
            AXSearch.first(AXQuery(role: kAXTextAreaRole, label: EditorLabels.editorTextArea), under: $0)
        } != nil
    }

    /// The label of the editor strip's selected chip (a file, viewer or terminal tab), or `nil`.
    @MainActor
    private func selectedChip(_ driver: TermTabDriver) -> String? {
        guard let window = driver.workspace.frontWindow,
              let strip = AXSearch.first(AXQuery(label: V1Labels.editorTabs), under: window)
        else { return nil }
        let selected = AXSearch.all(AXQuery(), under: strip).first { $0.bool(kAXSelectedAttribute) == true }
        return selected.map { TerminalAX.ownTexts($0).compactMap(\.self).joined(separator: " ") }
    }

    /// "1 of 2" (`terminal.imageViewer.position`).
    private static func position(_ number: Int) -> String {
        "\(number) of 2"
    }

    private static let stripesPath = "\"$PWD/\(FixtureContents.stripesFile)\""
    /// The second printed image: a copy of stripes.png in the shell's temp folder (overwritten by the next run).
    private static let otherName = "kite-imglink-other.png"
    /// The fixture shell is zsh (nested expansion); TMPDIR is unset on the hosted runner.
    private static let otherPath = "\"${${TMPDIR:-/tmp}%/}/\(otherName)\""
    /// stripes.png's size as the preview bar says it (the Z check's 640 × 400).
    private static let pixelSize = "640 × 400 pixels"
    /// The editor-sample's Swift file.
    private static let sampleFile = "Sample.swift"
    /// The terminal image viewer's texts (`terminal.imageViewer.*`).
    private static let viewer = "Image Viewer"
    private static let previous = "Previous Image"
    private static let close = "Close Image Viewer"
    private static let noImages = "No image path in this tab’s output yet."
    /// More lines than any terminal of the copy has rows, so every visible line holds a link.
    private static let fillLines = 200
    /// Lines that must show before the click (the screen is full of them).
    private static let shownLinesNeeded = 5
    /// Points from the terminal's leading edge to the click: past the padding, inside the path.
    private static let clickInset: CGFloat = 40
    /// Points from the terminal's top edge to the click: past the padding and the first (maybe wrapped) row.
    private static let clickTopInset: CGFloat = 40
}
