import AppKit
import CoreGraphics
import Foundation
import UX1CheckCore

/// Thrown when the tool cannot set a check up (an element is not in the AX tree, a fixture did not behave).
struct Blocked: Error, CustomStringConvertible {
    let description: String
}

/// The sub-results of the running check, kept when a step throws.
@MainActor
final class SubLog {
    private(set) var subs: [SubResult] = []
    private(set) var shots: [String] = []

    func add(_ sub: SubResult) {
        subs.append(sub)
        print("    \(sub.id) \(sub.status.rawValue): \(sub.reason)")
    }

    func addShots(_ names: [String]) {
        shots += names
    }
}

/// What every check uses: the session, AX reads, guarded input, timing and screenshots.
@MainActor
final class Live {
    let session: CopySession
    let ax: AXReader
    let menus: MenuReader
    let input: GuardedInput
    let screens: Screens
    let fixtures: FixtureMaker
    var pid: Int32 {
        session.pid
    }

    init(session: CopySession, input: GuardedInput, screens: Screens, fixtures: FixtureMaker) {
        self.session = session
        ax = AXReader(pid: session.pid)
        menus = MenuReader(reader: ax)
        self.input = input
        self.screens = screens
        self.fixtures = fixtures
    }

    func pause(_ seconds: Double) {
        RunLoop.current.run(until: Date() + seconds)
    }

    /// Milliseconds until `condition` holds, nil on timeout. Polls every `Timing.pollInterval`.
    func waitFor(_ timeout: Double = Timing.resultTimeout, _ condition: () -> Bool) -> Double? {
        let start = Date()
        while Date().timeIntervalSince(start) < timeout {
            if condition() {
                return Date().timeIntervalSince(start) * 1000
            }
            RunLoop.current.run(until: Date() + Timing.pollInterval)
        }
        return condition() ? Date().timeIntervalSince(start) * 1000 : nil
    }

    func centre(_ rect: CGRect) -> CGPoint {
        CGPoint(x: rect.midX, y: rect.midY)
    }

    func click(_ rect: CGRect) throws(FocusLost) {
        try input.move(to: centre(rect))
        pause(Timing.sweepStep)
        try input.click(at: centre(rect))
    }

    /// Click at `point`, then time until `condition` holds (the pointer is already there: no move first). One probe
    /// evaluation before the click measures its cost.
    func timedClick(at point: CGPoint, timeout: Double = Timing.resultTimeout, until condition: () -> Bool)
        throws(FocusLost) -> TimedSample
    {
        let cost = probeCost(condition)
        try input.click(at: point)
        return TimedSample(millis: waitFor(timeout, condition), probeCost: cost)
    }

    /// Like `timedClick`, for a key press or typed text.
    func timedAction(timeout: Double = Timing.resultTimeout, _ action: () throws -> Void, until condition: () -> Bool)
        throws -> TimedSample
    {
        let cost = probeCost(condition)
        try action()
        return TimedSample(millis: waitFor(timeout, condition), probeCost: cost)
    }

    func probeCost(_ condition: () -> Bool) -> Double {
        let start = Date()
        _ = condition()
        return Date().timeIntervalSince(start) * 1000
    }

    func key(_ chord: KeyChord) throws(FocusLost) {
        try input.key(chord, pid: pid)
    }

    func type(_ text: String) throws(FocusLost) {
        try input.type(text, pid: pid)
    }

    /// Performs a menu action: its own key equivalent posted to the PID when it has one, else AXPress on the item.
    @discardableResult
    func menu(_ path: [String]) throws -> String {
        guard let item = menus.item(path)
        else { throw Blocked(description: "menu item \(path.joined(separator: " > ")) not found") }
        if let chord = item.chord {
            try key(chord)
            return "key \(chord)"
        }
        try input.check()
        guard ax.press(item.element) else { throw Blocked(description: "AXPress on \(item.title) failed") }
        return "AXPress \(item.title)"
    }

    func snapshot() -> AXSnapshot {
        ax.snapshot()
    }

    func focus() -> FocusOwner {
        ax.focusOwner()
    }

    func shoot(_ name: String, into log: SubLog) {
        log.addShots(screens.shoot(name, pid: pid))
    }

    /// Brings the copy to the front at the start of a check (once; a refusal is a focus loss).
    func activateCopy() throws(FocusLost) {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier != pid {
            session.app.activate()
            pause(Timing.settle)
        }
        try input.check()
    }

    /// Waits until the main window's title names `project` (Kite titles the window with the active project).
    func waitShown(_ project: String, timeout: Double = Timing.projectOpenTimeout) -> Bool {
        waitFor(timeout) { ax.mainTitle.contains(project) } != nil
    }

    func gitLines(_ repo: String, _ arguments: [String]) -> [String] {
        Shell.git(fixtures.path(repo).path, arguments, home: fixtures.home).output
            .split(separator: "\n").map(String.init)
    }

    func stagedFiles(_ repo: String) -> Set<String> {
        Set(gitLines(repo, ["diff", "--cached", "--name-only"]).map { ($0 as NSString).lastPathComponent })
    }
}
