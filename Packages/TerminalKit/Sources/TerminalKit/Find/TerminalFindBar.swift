import AppKit
import CoreKit

/// The terminal's find bar (brief T12 B3, TE-IN-12): a search field, the match label ("3 of 120", "No results",
/// "… of 10,000+"), previous/next buttons, a case-sensitive toggle and a close button, shown at the top trailing edge
/// of the grid view. Return finds the next match, ⇧Return the previous one, Escape closes. It holds no find state:
/// every change goes out through the `on…` closures (the terminal view runs the search). Drawn as the level-3 card in
/// the app's theme colours when given (`colors`, round 3; `TerminalFindBar+Card`), else in the system's semantic
/// colours, so it follows light and dark; sizes from `TerminalFindLayout`; strings from `TerminalFindStrings`.
@MainActor
final class TerminalFindBar: NSView, NSSearchFieldDelegate {
    let searchField = TerminalFindField()
    let matchLabel = NSTextField(labelWithString: "")
    private(set) var previousButton = NSButton()
    private(set) var nextButton = NSButton()
    private(set) var caseButton = NSButton()
    private(set) var closeButton = NSButton()

    var onQueryChange: ((String) -> Void)?
    var onNext: (() -> Void)?
    var onPrevious: (() -> Void)?
    var onCaseSensitiveChange: ((Bool) -> Void)?
    var onClose: (() -> Void)?

    /// The card's colours (`TerminalTheme.findBar`, from the app's theme); `nil` uses the system's semantic colours.
    var colors: TerminalFindBarColors? {
        didSet {
            applyCardStyle()
        }
    }

    /// The card's two shadows (`TerminalFindBar+Card`): shadow-only layers masked to the outside of the card, so they
    /// never tint the fill that `draw(_:)` paints.
    let contactShadowLayer = CALayer()
    let ambientShadowLayer = CALayer()

    /// Where the find field's editor sends text-finder actions (the terminal view).
    var finderTarget: NSResponder? {
        get { searchField.finderEditor?.finderTarget }
        set { searchField.finderEditor?.finderTarget = newValue }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        previousButton = makeButton(
            TerminalFindLayout.previousSymbol,
            TerminalFindStrings.previous,
            #selector(previous)
        )
        nextButton = makeButton(TerminalFindLayout.nextSymbol, TerminalFindStrings.next, #selector(next))
        caseButton = makeButton(
            TerminalFindLayout.caseSensitiveSymbol, TerminalFindStrings.caseSensitive, #selector(caseToggled)
        )
        caseButton.setButtonType(.pushOnPushOff)
        caseButton.bezelStyle = .accessoryBarAction
        caseButton.isBordered = true
        closeButton = makeButton(TerminalFindLayout.closeSymbol, TerminalFindStrings.close, #selector(close))
        configureField()
        installCard()
        layoutControls()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    override var isFlipped: Bool {
        true
    }

    override func layout() {
        super.layout()
        applyCardStyle()
    }

    override func draw(_: NSRect) {
        drawCard()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyCardStyle()
    }

    /// Whether the case-sensitive toggle is on.
    var isCaseSensitive: Bool {
        caseButton.state == .on
    }

    /// Shows the match count: nothing for an empty query, "No results", or the position of the current match.
    func showCount(current: Int?, total: Int, isTruncated: Bool, hasQuery: Bool) {
        guard hasQuery else {
            matchLabel.stringValue = ""
            return
        }
        guard let current, total > 0 else {
            matchLabel.stringValue = TerminalFindStrings.noResults
            return
        }
        matchLabel.stringValue = TerminalFindStrings.position(
            current: current + 1, total: total, isTruncated: isTruncated
        )
    }

    /// True when the find field is being edited (its field editor is the window's first responder).
    var isEditingQuery: Bool {
        guard let editor = searchField.currentEditor() else {
            return false
        }
        return window?.firstResponder === editor
    }

    // MARK: - Field delegate

    func controlTextDidChange(_: Notification) {
        onQueryChange?(searchField.stringValue)
    }

    func control(_: NSControl, textView _: NSTextView, doCommandBy selector: Selector) -> Bool {
        handle(command: selector, shiftHeld: NSApp.currentEvent?.modifierFlags.contains(.shift) ?? false)
    }

    /// Return → next (⇧Return → previous); Escape → close. Other commands are left to the field.
    func handle(command selector: Selector, shiftHeld: Bool) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)):
            shiftHeld ? onPrevious?() : onNext?()
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            onClose?()
            return true
        default:
            return false
        }
    }

    // MARK: - Actions

    @objc private func previous() {
        onPrevious?()
    }

    @objc private func next() {
        onNext?()
    }

    @objc private func caseToggled() {
        onCaseSensitiveChange?(isCaseSensitive)
    }

    @objc private func close() {
        onClose?()
    }
}
