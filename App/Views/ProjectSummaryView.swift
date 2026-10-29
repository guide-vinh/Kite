import SwiftUI

/// Main area with nothing selected: the project folder's Get Info block (its real folder icon, name and path).
struct ProjectSummaryView: View {
    let project: Project
    let icons: FileIconStore

    var body: some View {
        FileInfoBlockView(
            icon: .detailItem(url: project.url, isDirectory: true, isPackage: false, isSymlink: false),
            icons: icons,
            name: project.name,
            path: project.displayPath
        )
    }
}
