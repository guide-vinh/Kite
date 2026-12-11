import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`) for the tree context menu step: the name sheet
/// (Rename with a validation message) and the Move to Trash confirmation, in light and dark. An open `NSMenu` cannot
/// be drawn offscreen, so the context menu itself is not rendered. The confirmation is drawn as an `NSAlert` with the
/// dialog's exact texts (SwiftUI's `confirmationDialog` on macOS is presented as such an alert sheet).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FileActionsSnapshotTests {
    private static let sheetSize = NSSize(width: Layout.nameSheetWidth.base, height: 190)

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func nameSheet() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let folder = URL(filePath: "/projects/kite/Sources", directoryHint: .isDirectory)
        var prompt = FileNamePrompt(
            kind: .rename(item: folder.appending(path: "main.swift"), isFolder: false), folder: folder,
            text: "main:2.swift"
        )
        prompt.showsValidation = true
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let sheet = FileNameSheet(prompt: prompt, text: .constant(prompt.text), confirm: {}, cancel: {})
                .background(Color(nsColor: .windowBackgroundColor))
            let window = SnapshotRenderer.window(with: sheet, appearance: appearance, size: Self.sheetSize)
            try await SnapshotRenderer.render(window, name: "cm-sheet", appearance: appearanceName, in: directory)
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func trashConfirmation() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let alert = NSAlert()
            alert.messageText = String(localized: "trash.confirm.title \("main.swift")", table: "Workspace")
            alert.informativeText = String(localized: "trash.confirm.message", table: "Workspace")
            let trash = alert.addButton(withTitle: String(localized: "trash.confirm.button", table: "Workspace"))
            trash.hasDestructiveAction = true
            trash.keyEquivalent = "\r" // The default button (ADR 2026-12-11 trash-confirm-default).
            alert.addButton(withTitle: String(localized: "trash.confirm.cancel", table: "Workspace"))
            alert.window.appearance = NSAppearance(named: appearance)
            alert.layout()
            try await SnapshotRenderer.render(
                alert.window, name: "cm-trash", appearance: appearanceName, in: directory,
                backdrop: AlertBackdrop.color(appearance)
            )
        }
    }
}
