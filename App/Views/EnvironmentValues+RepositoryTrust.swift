import SwiftUI

extension EnvironmentValues {
    /// The app's trust step (GITTRUST), set on every project window; `nil` (renders, tests) shows no trust sheet.
    @Entry var repositoryTrust: RepositoryTrustViewModel?
}
