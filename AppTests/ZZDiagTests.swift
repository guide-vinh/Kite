import AppKit
import Foundation
@testable import Kite
import Testing

@MainActor
@Suite(.serialized)
struct ZZDiagTests {
    func bigger() -> NSMenuItem? {
        NSApp.mainMenu.flatMap { MainMenuProbe.items(in: $0) }?.first {
            $0.title == String(localized: "menu.view.bigger") && $0.identifier != CodeFontBiggerAlias.identifier
        }
    }

    func describe(_ tag: String, _ item: NSMenuItem?, _ ref: NSMenuItem?) {
        NSLog("KITEDIAG %@ same=%d key=%@ mask=%lu target=%@", tag, item === ref ? 1 : 0,
              item?.keyEquivalent ?? "nil", item?.keyEquivalentModifierMask.rawValue ?? 0,
              String(describing: item?.target))
    }

    @Test func identityAcrossUpdates() async throws {
        let settings = try await MainMenuProbe.appKeymapSettings()
        _ = try await MainMenuProbe.allItems()
        let first = bigger()
        describe("start", first, first)
        let viewMenu = try #require(first?.menu)
        viewMenu.delegate?.menuNeedsUpdate?(viewMenu)
        describe("afterUpdateNoChange", bigger(), first)
        settings.preset = .kiteClassic
        describe("rightAfterSet", bigger(), first)
        for step in 0 ..< 6 {
            try await Task.sleep(for: .milliseconds(50))
            describe("t\(step)", bigger(), first)
        }
        let second = bigger()
        second?.menu?.delegate?.menuNeedsUpdate?(viewMenu)
        describe("afterExplicitUpdate", bigger(), second)
        settings.preset = .jetBrains
        for step in 0 ..< 6 {
            try await Task.sleep(for: .milliseconds(50))
            describe("back\(step)", bigger(), second)
        }
        let third = bigger()
        let recorder = MenuActionRecorder()
        let restore = try recorder.swap(into: #require(third))
        let shortcut = try #require(settings.keymap.shortcut(for: .codeFontBigger))
        let mainMenu = try #require(NSApp.mainMenu)
        let handled = try mainMenu.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut))
        restore()
        NSLog("KITEDIAG pke handled=%d calls=%d", handled ? 1 : 0, recorder.calls)
        describe("afterPKE", bigger(), third)
    }
}
