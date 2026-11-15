import SwiftUI

extension EnvironmentValues {
    /// Whether `FirstClickChrome` lets its chrome act on the click that activates the window (UX1-12); `true` in the
    /// app. Hosted tests that drive a key window's double click set it to `false`: the test app is never active, so
    /// every click there is an activating one, and SwiftUI does not count an activating click toward a double tap.
    @Entry var takesFirstClicks = true
}
