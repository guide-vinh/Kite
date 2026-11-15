import SwiftUI

extension EnvironmentValues {
    /// Records each `ProjectWindowContent` body evaluation (`nil`: nothing; tests set it, UX1-01).
    @Entry var projectContentRenderLog: ProjectContentRenderLog?
}
