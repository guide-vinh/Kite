import SwiftUI

/// What a diff tab's hunk header chips are made from (`DiffTabView`): when one of these changes, they are made again.
struct HunkAccessoryInputs: Equatable {
    let actions: [GitHunkAction]
    let count: Int
    let theme: ThemeID
    let scale: UIScale
    let locale: String
    let colorScheme: ColorScheme
}
