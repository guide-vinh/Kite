import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// A11Y, the coordinator's introduction (HUBINTRO) as a real sheet (fakes only, nothing starts): the sheet's window
/// names Start its default and Cancel its cancel button for assistive apps (LIVE5 found neither: SwiftUI's buttons set
/// no `defaultButtonCell`); the press an assistive app sends to the default button starts, to the cancel button
/// cancels; Esc cancels and Return starts from the keyboard; Change… has its hint.
@MainActor
@Suite(.serialized)
struct CoordinatorIntroAccessibilityHostedTests {
    private static let hub = URL(filePath: "/Developer/Kite Hub", directoryHint: .isDirectory)
    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])
    private static let returnKey = Shortcut(key: KeyEquivalent.return.character, modifiers: [])

    @MainActor
    private final class Launches {
        var count = 0
    }

    @MainActor
    private struct Host {
        let window: NSWindow
        let intro: CoordinatorIntroViewModel
        let launches: Launches
        let probe = SheetProbe()
    }

    private func host() -> Host {
        LayoutElementCollector.enableAccessibility()
        let launches = Launches()
        let intro = CoordinatorIntroViewModel(.init(
            store: FakeSettingsStore(),
            launch: { _, _, _ in
                launches.count += 1
                return false
            },
            plannedHub: { _ in Self.hub },
            chooseFolder: { nil },
            currentProject: { nil },
            tileState: { _ in .none }
        ))
        let window = SnapshotRenderer.window(
            with: ZStack {
                Color.clear
                CoordinatorIntroDialogs(intro: intro, window: .welcome)
            },
            appearance: .aqua
        )
        window.makeKeyAndOrderFront(nil)
        return Host(window: window, intro: intro, launches: launches)
    }

    private func openSheet(_ host: Host) async throws -> NSWindow {
        await host.intro.trigger(presenter: nil, errors: nil, from: nil)
        #expect(await Poll.until { host.window.attachedSheet != nil }, "the introduction is up")
        let sheet = try #require(host.window.attachedSheet)
        sheet.makeKey()
        return sheet
    }

    private func identifier(of element: Any?) -> String? {
        guard let object = element as? NSObject,
              object.responds(to: NSSelectorFromString("accessibilityIdentifier"))
        else {
            return nil
        }
        return object.value(forKey: "accessibilityIdentifier") as? String
    }

    @Test func theSheetNamesStartItsDefaultAndCancelItsCancelButton() async throws {
        let host = host()
        let sheet = try await openSheet(host)
        let start = await host.probe.button(CoordinatorIntroText.start(), in: sheet)
        let cancel = await host.probe.button(CoordinatorIntroText.cancel(), in: sheet)
        #expect(start != nil && cancel != nil, "Start and Cancel are exposed")
        #expect(
            await Poll.until { sheet.accessibilityDefaultButton() != nil && sheet.accessibilityCancelButton() != nil },
            "the sheet reports its default and cancel buttons"
        )
        #expect(identifier(of: sheet.accessibilityDefaultButton()) == CoordinatorIntroSheet.AccessibilityID.start)
        #expect(identifier(of: sheet.accessibilityCancelButton()) == CoordinatorIntroSheet.AccessibilityID.cancel)

        let defaultButton = try #require(sheet.accessibilityDefaultButton() as? NSObject)
        host.probe.pressAccessibly(defaultButton)
        #expect(await Poll.until { host.launches.count == 1 }, "the default button's press starts")
        #expect(await Poll.until { host.window.attachedSheet == nil })

        let again = try await openSheet(host)
        #expect(await Poll.until { again.accessibilityCancelButton() != nil })
        let cancelButton = try #require(again.accessibilityCancelButton() as? NSObject)
        host.probe.pressAccessibly(cancelButton)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "the cancel button's press closes it")
        #expect(host.launches.count == 1, "and starts nothing")
        host.window.close()
    }

    @Test func escCancelsReturnStartsAndChangeHasItsHint() async throws {
        let host = host()
        let sheet = try await openSheet(host)
        let change = try #require(await host.probe.button(CoordinatorIntroText.change(), in: sheet))
        let help = change.responds(to: NSSelectorFromString("accessibilityHelp"))
            ? change.value(forKey: "accessibilityHelp") as? String : nil
        #expect(help == CoordinatorIntroText.changeHelp(), "Change… says what it does")

        try await host.probe.press(Self.escape, in: sheet)
        #expect(await Poll.until { host.window.attachedSheet == nil }, "Esc closes it")
        #expect(host.launches.count == 0, "Esc starts nothing")

        let again = try await openSheet(host)
        _ = await host.probe.button(CoordinatorIntroText.start(), in: again)
        try await host.probe.press(Self.returnKey, in: again)
        #expect(await Poll.until { host.launches.count == 1 }, "Return starts")
        host.window.close()
    }
}
