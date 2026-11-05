import AppKit

/// Building and laying out the find bar's controls (brief T12 B3).
extension TerminalFindBar {
    /// A borderless button showing SF Symbol `symbol`, with `label` as its accessibility label and tooltip.
    func makeButton(_ symbol: String, _ label: String, _ action: Selector) -> NSButton {
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: label) ?? NSImage()
        let button = NSButton(image: image, target: self, action: action)
        button.isBordered = false
        button.toolTip = label
        button.setAccessibilityLabel(label)
        return button
    }

    func configureField() {
        searchField.delegate = self
        searchField.placeholderString = TerminalFindStrings.fieldPlaceholder
        searchField.setAccessibilityLabel(TerminalFindStrings.fieldLabel)
        searchField.sendsSearchStringImmediately = true
        searchField.focusRingType = .default
        matchLabel.textColor = .secondaryLabelColor
        matchLabel.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        matchLabel.alignment = .center
        matchLabel.lineBreakMode = .byTruncatingTail
    }

    /// One horizontal stack: field, label, previous, next, case, close; padded inside the bar.
    func layoutControls() {
        let stack = NSStackView(views: [searchField, matchLabel, previousButton, nextButton, caseButton, closeButton])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = TerminalFindLayout.controlSpacing
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: TerminalFindLayout.barHorizontalPadding),
            stack.trailingAnchor.constraint(
                equalTo: trailingAnchor,
                constant: -TerminalFindLayout.barHorizontalPadding
            ),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: TerminalFindLayout.barVerticalPadding),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -TerminalFindLayout.barVerticalPadding),
            searchField.widthAnchor.constraint(equalToConstant: TerminalFindLayout.searchFieldWidth),
            matchLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: TerminalFindLayout.matchLabelMinimumWidth),
        ])
    }

    /// Places the bar at the top trailing edge of `container` (Auto Layout; it follows the container's size).
    func attach(to container: NSView) {
        translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(self)
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: container.topAnchor, constant: TerminalFindLayout.barMargin),
            trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -TerminalFindLayout.barMargin),
        ])
    }
}
