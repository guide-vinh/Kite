import Foundation

/// Durations of V1.updater.
public extension Timing {
    /// The first network sample is taken this long after the copy's launch (brief LC1-p8: launch + 10 s).
    static let updaterLaunchQuiet: Duration = .seconds(10)
    /// V1.updater upper bound (launch quiet time, the menu read, Settings open and closed).
    static let updaterCheckTimeout: Duration = .seconds(90)
}
