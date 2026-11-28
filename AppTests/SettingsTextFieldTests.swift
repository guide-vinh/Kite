import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Settings text fields (`SettingsTextField`, brief V1a): the height comes from the text size, never from what the
/// field measured; edits, the keyboard focus, Search Everywhere's focus request and the AI Session field's plain
/// editing reach their owners.
@MainActor
struct SettingsTextFieldTests {
    private static let windowSize = NSSize(width: 600, height: 400)

    private func host(_ content: some View, size: UITextSize = .extraLarge) -> NSWindow {
        HostingWindowFactory.makeWindow(
            with: content.environment(\.uiScale, size.scale), size: Self.windowSize, appearsKey: true
        )
    }

    private func field(in window: NSWindow) async throws -> SettingsNativeTextField {
        var found: SettingsNativeTextField?
        _ = await Poll.until {
            found = window.contentView.flatMap { Self.fields(in: $0).first }
            return found != nil
        }
        return try #require(found)
    }

    private static func fields(in view: NSView) -> [SettingsNativeTextField] {
        (view as? SettingsNativeTextField).map { [$0] } ?? view.subviews.flatMap(fields(in:))
    }

    /// The table is the default line height of the field's font at every text size: the height SwiftUI's `TextField`
    /// gave these fields, so the renders keep their look.
    @Test(arguments: UITextSize.allCases)
    func theHeightTableIsTheLineHeightOfTheFont(size: UITextSize) {
        let font = SettingsTextFieldStyle(scale: size.scale, theme: .kiteSky).font
        let lineHeight = NSLayoutManager().defaultLineHeight(for: font)
        #expect(Layout.settingsTextFieldTextHeight.height(at: size.scale) == lineHeight)
    }

    /// SwiftUI's `TextField` once kept a height measured with another font than the one it drew (16 pt for 20 pt at
    /// Extra Large), so the text sat 2 pt low. Here the field holds a 13 pt font when SwiftUI lays it out again: its
    /// height is still the Extra Large line, because it never comes from the field.
    @Test func theHeightNeverComesFromTheField() async throws {
        let model = SettingsTextFieldModel()
        let window = host(AISessionCommandFieldHost(model: model))
        defer { window.close() }
        let field = try await field(in: window)
        let expected = Layout.settingsTextFieldTextHeight.height(at: UITextSize.extraLarge.scale)
        #expect(await Poll.until { field.frame.height == expected })
        #expect(field.font?.pointSize == UITextSize.extraLarge.scale.resolvedSize(Typography.settingsRowTitle))
        field.font = .systemFont(ofSize: Typography.settingsRowTitle.size)
        field.invalidateIntrinsicContentSize()
        model.error = .containsControlCharacter // A new layout of the field's row.
        #expect(await Poll.until { field.frame.height == expected && field.superview?.needsLayout == false })
        window.layoutIfNeeded()
        #expect(field.frame.height == expected)
    }

    @Test func typingReachesTheBindingAndTextFromOutsideReachesTheField() async throws {
        let model = SettingsTextFieldModel()
        let window = host(AISessionCommandFieldHost(model: model))
        defer { window.close() }
        let field = try await field(in: window)
        #expect(field.stringValue == model.text)
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)
        editor.selectAll(nil)
        editor.insertText("kite-tool --flag", replacementRange: editor.selectedRange())
        #expect(model.text == "kite-tool --flag")
        model.text = "other"
        #expect(await Poll.until { field.stringValue == "other" })
    }

    @Test func theFocusFollowsTheKeyboard() async throws {
        let model = SettingsTextFieldModel()
        let window = host(AISessionCommandFieldHost(model: model, bare: true))
        defer { window.close() }
        let field = try await field(in: window)
        #expect(!model.isFocused)
        #expect(window.makeFirstResponder(field))
        #expect(await Poll.until { model.isFocused })
        #expect(window.makeFirstResponder(nil))
        #expect(await Poll.until { !model.isFocused })
        model.isFocused = true
        #expect(await Poll.until { field.isEditing })
    }

    /// A command line is typed as it is: no smart quotes or dashes, no correction or replacement.
    @Test func theAISessionFieldEditsWithoutAutomaticChanges() async throws {
        let window = host(AISessionCommandFieldHost(model: SettingsTextFieldModel()))
        defer { window.close() }
        let field = try await field(in: window)
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)
        #expect(!editor.isAutomaticQuoteSubstitutionEnabled)
        #expect(!editor.isAutomaticDashSubstitutionEnabled)
        #expect(!editor.isAutomaticSpellingCorrectionEnabled)
        #expect(!editor.isAutomaticTextReplacementEnabled)
    }

    @Test func theFieldsAreNamedForVoiceOverAndShowTheirPlaceholder() async throws {
        let window = host(AISessionCommandFieldHost(model: SettingsTextFieldModel()), size: .medium)
        defer { window.close() }
        let field = try await field(in: window)
        let label = String(localized: "settings.general.aiSession.field", table: "Settings")
        #expect(field.accessibilityLabel() == label)
        #expect(field.placeholderAttributedString?.string == AISessionCommand.defaultCommand)
        let height = Layout.settingsTextFieldTextHeight.height(at: .medium)
        #expect(await Poll.until { field.frame.height == height })
    }

    /// Search Everywhere's Settings row for the Keymap shortcuts gives the search field the keyboard.
    @Test func searchEverywhereFocusesTheKeymapSearch() async throws {
        let navigation = SettingsNavigationViewModel(selectedTab: .keymap)
        let keymap = KeymapSettingsViewModel(store: FakeSettingsStore())
        let window = host(KeymapSettingsView(viewModel: keymap).environment(navigation))
        defer { window.close() }
        let field = try await field(in: window)
        #expect(!field.isEditing)
        navigation.show(.keymapShortcuts)
        #expect(await Poll.until { field.isEditing })
        field.currentEditor()?.insertText("AI")
        #expect(await Poll.until { keymap.searchText == "AI" })
    }
}
