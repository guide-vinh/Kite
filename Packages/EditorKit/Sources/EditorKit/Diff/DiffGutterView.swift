import AppKit

/// A column's line numbers and coloured bar: a ruler, so they stay in place while the code scrolls sideways. Draws only
/// the visible rows.
final class DiffGutterView: NSRulerView {
    /// Which line numbers the column shows.
    enum Numbers: Sendable, Equatable {
        case both
        case old
        case new
    }

    var numbers: Numbers
    var columnView: () -> DiffColumnView?

    init(scrollView: NSScrollView, numbers: Numbers, columnView: @escaping () -> DiffColumnView?) {
        self.numbers = numbers
        self.columnView = columnView
        super.init(scrollView: scrollView, orientation: .verticalRuler)
    }

    /// Not used: the gutter is never loaded from a nib or archive.
    required init(coder: NSCoder) {
        numbers = .both
        columnView = { nil }
        super.init(coder: coder)
    }

    override var isFlipped: Bool {
        true
    }

    override var requiredThickness: CGFloat {
        ruleThickness
    }

    /// Sets the width for `metrics`.
    func applyMetrics(_ metrics: DiffMetrics) {
        let columns: CGFloat = numbers == .both ? 2 : 1
        ruleThickness = CGFloat(metrics.barWidth) + columns * CGFloat(metrics.numberColumnWidth)
    }

    /// Only the gutter's own bounds: the dirty rect may reach the text next to the ruler (see `LineNumberGutterView`).
    override func draw(_ dirtyRect: NSRect) {
        let area = dirtyRect.intersection(bounds)
        guard let view = columnView() else {
            return
        }
        NSColor(view.configuration.syntax.gutterBackground).setFill()
        area.fill()
        let offset = scrollView?.contentView.bounds.minY ?? 0
        let geometry = view.geometry
        for index in geometry.rows(from: area.minY + offset, to: area.maxY + offset) {
            let top = geometry.top(ofRow: index) - offset
            let rect = NSRect(x: 0, y: top, width: bounds.width, height: geometry.height(ofRow: index))
            draw(view.column.rows[index], in: rect, configuration: view.configuration)
        }
    }

    private func draw(_ row: DiffRow, in rect: NSRect, configuration: DiffViewConfiguration) {
        let metrics = configuration.metrics
        if let band = DiffRowColors.band(of: row.kind, colors: configuration.colors) {
            NSColor(band).setFill()
            rect.fill(using: .sourceOver)
        }
        if let bar = DiffRowColors.bar(of: row.kind, colors: configuration.colors) {
            NSColor(bar).setFill()
            NSRect(x: 0, y: rect.minY, width: CGFloat(metrics.barWidth), height: rect.height).fill()
        }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: CGFloat(metrics.numberFontSize), weight: .regular),
            .foregroundColor: NSColor(configuration.syntax.lineNumber),
        ]
        let shown: [Int?] = switch numbers {
        case .both: [row.oldNumber, row.newNumber]
        case .old: [row.oldNumber]
        case .new: [row.newNumber]
        }
        var trailing = CGFloat(metrics.barWidth)
        for number in shown {
            trailing += CGFloat(metrics.numberColumnWidth)
            guard let number else { continue }
            let text = NSAttributedString(string: String(number), attributes: attributes)
            let size = text.size()
            let x = trailing - size.width - CGFloat(metrics.numberTrailingInset)
            text.draw(at: NSPoint(x: x, y: rect.minY + (rect.height - size.height) / 2))
        }
    }
}
