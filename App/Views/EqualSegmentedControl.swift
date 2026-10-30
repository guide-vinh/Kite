import AppKit
import SwiftUI

/// A native segmented control that stretches to the width SwiftUI offers; its text segments share the width equally
/// (`segmentDistribution = .fillEqually`, the default) or in proportion to their labels (`.fillProportionally`).
/// Optional symbol segments follow the text segments with a fixed width (an SF Symbol, its title as tooltip and
/// VoiceOver description).
struct EqualSegmentedControl: NSViewRepresentable {
    /// A segment showing an SF Symbol instead of text.
    struct SymbolSegment: Equatable {
        let symbolName: String
        /// Tooltip and accessibility description.
        let title: String
        let width: CGFloat
    }

    let labels: [String]
    var symbols: [SymbolSegment] = []
    var distribution: NSSegmentedControl.Distribution = .fillEqually
    let accessibilityLabel: String
    @Binding var selectedIndex: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(selectedIndex: $selectedIndex)
    }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let control = NSSegmentedControl(
            labels: labels,
            trackingMode: .selectOne,
            target: context.coordinator,
            action: #selector(Coordinator.changed(_:))
        )
        control.segmentDistribution = distribution
        control.setContentHuggingPriority(.defaultLow, for: .horizontal)
        control.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return control
    }

    func updateNSView(_ control: NSSegmentedControl, context: Context) {
        context.coordinator.selectedIndex = $selectedIndex
        if control.segmentCount != labels.count + symbols.count {
            control.segmentCount = labels.count + symbols.count
        }
        for (index, label) in labels.enumerated() where control.label(forSegment: index) != label {
            control.setLabel(label, forSegment: index)
        }
        for (offset, symbol) in symbols.enumerated() {
            apply(symbol, to: control, at: labels.count + offset)
        }
        control.selectedSegment = selectedIndex
        control.setAccessibilityLabel(accessibilityLabel)
    }

    private func apply(_ symbol: SymbolSegment, to control: NSSegmentedControl, at index: Int) {
        guard control.toolTip(forSegment: index) != symbol.title || control.image(forSegment: index) == nil else {
            return
        }
        control.setLabel("", forSegment: index)
        control.setImage(
            NSImage(systemSymbolName: symbol.symbolName, accessibilityDescription: symbol.title), forSegment: index
        )
        control.setImageScaling(.scaleProportionallyDown, forSegment: index)
        control.setToolTip(symbol.title, forSegment: index)
        control.setWidth(symbol.width, forSegment: index)
    }

    @MainActor
    final class Coordinator: NSObject {
        var selectedIndex: Binding<Int>

        init(selectedIndex: Binding<Int>) {
            self.selectedIndex = selectedIndex
        }

        @objc func changed(_ sender: NSSegmentedControl) {
            selectedIndex.wrappedValue = sender.selectedSegment
        }
    }
}
