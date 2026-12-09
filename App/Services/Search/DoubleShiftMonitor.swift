import AppKit

/// Double-⇧ (Search Everywhere): an app-wide event monitor (ADR 0034; ⌘` has the other, `ProjectCycleKeyMonitor`). No
/// menu key equivalent can express "Shift tapped twice" — a key equivalent needs a key, and Shift alone produces only
/// `flagsChanged` events, which menus never see — so a local monitor for `.flagsChanged` and `.keyDown` feeds every
/// such event to `DoubleShiftDetector` and calls `onDoubleShift` when it completes a double tap.
///
/// It only observes: the handler always returns the event unchanged, so every key and modifier still reaches the
/// focused view (the terminal and the editor get exactly what they got before). A local monitor sees events before
/// any view, so double-⇧ works with the terminal focused too. Installed once by the composition root (`KiteApp`) and
/// removed when the app terminates (`KiteAppDelegate`).
@MainActor
final class DoubleShiftMonitor {
    static let eventMask: NSEvent.EventTypeMask = [.flagsChanged, .keyDown]

    private let installer: any EventMonitorInstalling
    private var detector: DoubleShiftDetector
    private let onDoubleShift: @MainActor () -> Void
    private var token: Any?

    init(
        installer: any EventMonitorInstalling,
        detector: DoubleShiftDetector,
        onDoubleShift: @escaping @MainActor () -> Void
    ) {
        self.installer = installer
        self.detector = detector
        self.onDoubleShift = onDoubleShift
    }

    var isInstalled: Bool {
        token != nil
    }

    /// Installs the monitor (once; a second call does nothing).
    func install() {
        guard token == nil else {
            return
        }
        token = installer.addLocalMonitor(matching: Self.eventMask) { [weak self] event in
            MainActor.assumeIsolated {
                self?.observe(event)
            }
            return event
        }
    }

    func remove() {
        guard let token else {
            return
        }
        installer.removeMonitor(token)
        self.token = nil
    }

    /// Feeds `event` to the detector (AppKit delivers events on the main thread).
    func observe(_ event: NSEvent) {
        let input: DoubleShiftDetector.Input
        switch event.type {
        case .flagsChanged: input = .modifiersChanged(event.modifierFlags)
        case .keyDown: input = .keyDown
        default: return
        }
        if detector.handle(input) {
            onDoubleShift()
        }
    }
}
