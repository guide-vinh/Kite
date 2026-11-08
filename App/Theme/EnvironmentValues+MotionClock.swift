import SwiftUI

extension EnvironmentValues {
    /// The clock of the time-driven Git views (`MotionClock`): the wall clock, unless a render pins a phase.
    @Entry var motionClock = MotionClock.live
}
