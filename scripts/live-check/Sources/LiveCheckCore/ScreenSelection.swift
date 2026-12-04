import Foundation

/// SECONDSCREEN: the screen the copy's windows open on, so the person keeps the main display. Pure, tested with fake
/// screen geometries.
public enum ScreenSelection {
    /// Why a choice cannot be met.
    public enum Failure: Error, Equatable, LocalizedError {
        case noScreens
        case badChoice(String)
        case indexOutOfRange(Int, count: Int)

        public var errorDescription: String? {
            switch self {
            case .noScreens:
                "no screen found"
            case let .badChoice(value):
                "\(ScreenChoice.environmentKey)=\(value): use main, secondary or a screen index"
            case let .indexOutOfRange(index, count):
                "\(ScreenChoice.environmentKey)=\(index) but there are \(count) screens (0 to \(count - 1))"
            }
        }
    }

    /// The target screen among `screens` (the system's order) for `choice`; `mainID` is the main screen's display id
    /// (`NSScreen.main`, the first screen when unknown). `.secondary` is the largest screen that is not the main one
    /// (the earlier one on a tie), or the main one when it is the only screen.
    public static func target(
        screens: [ScreenGeometry], mainID: UInt32?, choice: ScreenChoice
    ) throws(Failure) -> ScreenGeometry {
        guard let first = screens.first else { throw .noScreens }
        let main = screens.first { $0.displayID == mainID } ?? first
        switch choice {
        case .main:
            return main
        case .secondary:
            var best: ScreenGeometry?
            for screen in screens where screen.displayID != main.displayID && screen.area > (best?.area ?? 0) {
                best = screen
            }
            return best ?? main
        case let .index(index):
            guard screens.indices.contains(index) else { throw .indexOutOfRange(index, count: screens.count) }
            return screens[index]
        }
    }

    /// The copy's launch arguments for `target`: `CopyHook.screenArgument` and its display id, or none when the
    /// target is the main screen (the copy then places nothing; a single display, a hosted runner).
    public static func launchArguments(
        target: ScreenGeometry, mainID: UInt32?, screens: [ScreenGeometry]
    ) -> [String] {
        let main = screens.first { $0.displayID == mainID } ?? screens.first
        guard target.displayID != main?.displayID else { return [] }
        return [CopyHook.screenArgument, String(target.displayID)]
    }

    /// One line for the run's log: which screen and why.
    public static func describe(_ target: ScreenGeometry, mainID: UInt32?, screenCount: Int) -> String {
        let size = "\(Int(target.frame.width))×\(Int(target.frame.height)) pt"
        let role = target.displayID == mainID ? "the main screen" : "not the main screen"
        return "copy windows on display \(target.displayID) (\(size), \(role), \(screenCount) screens)"
    }
}
