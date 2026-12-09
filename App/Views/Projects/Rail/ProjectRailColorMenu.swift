import SwiftUI

/// The context menu's Color ▸ submenu (spec §1, §3): "Automatic" (the hash colour), then the seven fills by name, the
/// current choice checked. Names only, no swatches: a SwiftUI menu item draws its image as a monochrome template in an
/// `NSMenu`, which would not show the colour. The choice applies in every window at once and is remembered.
struct ProjectRailColorMenu: View {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let url: URL

    var body: some View {
        Menu {
            Picker(selection: selection) {
                Text("projectRail.color.automatic", tableName: Self.table)
                    .tag(ProjectAvatarColor?.none)
                Divider()
                ForEach(ProjectAvatarColor.allCases, id: \.self) { color in
                    Text(Self.titleKey(for: color), tableName: Self.table)
                        .tag(ProjectAvatarColor?.some(color))
                }
            } label: {
                Text("projectRail.menu.color", tableName: Self.table)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            Text("projectRail.menu.color", tableName: Self.table)
        }
    }

    private var selection: Binding<ProjectAvatarColor?> {
        Binding(
            get: { viewModel.avatarOverride(for: url) },
            set: { viewModel.setAvatarColor($0, for: url) }
        )
    }

    /// The colour's menu title key ("Sky", "Fern", …).
    static func titleKey(for color: ProjectAvatarColor) -> LocalizedStringKey {
        switch color {
        case .sky: "projectRail.color.sky"
        case .fern: "projectRail.color.fern"
        case .paper: "projectRail.color.paper"
        case .dusk: "projectRail.color.dusk"
        case .violet: "projectRail.color.violet"
        case .teal: "projectRail.color.teal"
        case .graphite: "projectRail.color.graphite"
        }
    }
}
