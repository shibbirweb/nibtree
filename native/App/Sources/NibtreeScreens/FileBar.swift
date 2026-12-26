import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The slim bar of a file (Settings > Appearance > File toolbar, `src/lib/views/files/FileBar.svelte`): its path and
/// what state it is in, then Copy Path. A click on the path does nothing before the Navigation Bar of part 27.
struct FileBar: View {
    let path: String
    let crumbs: [FileCrumb]
    let parts: FileToolbar
    let isAtBottom: Bool
    let isDirty: Bool
    let tone: FileTone?
    let copyPath: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NToolbar(
            variant: .file, label: "File actions", placement: isAtBottom ? .bottom : .top, responsive: true,
            content: {
                if parts.breadcrumbs {
                    NBreadcrumbs(crumbs: crumbs.map { crumb(of: $0) }, label: "Navigation bar").help(path)
                }
                if parts.badges {
                    badges
                }
            },
            end: {
                if parts.copyPath {
                    NIconButton(
                        icon: .copy, label: "Copy relative path", iconSize: .compact, size: .tool, action: copyPath)
                }
            })
    }

    @ViewBuilder
    private var badges: some View {
        if isDirty {
            NPill("Unsaved", tone: .warning, dotAt: .compact).help("Unsaved changes")
        }
        switch tone {
        case .conflict: NPill("Conflicted", tone: .danger, dotAt: .compact).help("Conflicted")
        case .added: NPill("New file", tone: .success, dotAt: .compact).help("New file")
        case .modified: NPill("Modified", tone: .accent, dotAt: .compact).help("Modified")
        case .deleted, nil: EmptyView()
        }
    }

    private func crumb(of crumb: FileCrumb) -> NCrumb {
        if crumb.kind == .file {
            return NCrumb(crumb.name, fileIcon: FileIcons.view(for: crumb.name, in: colorScheme), kind: .file)
        }
        let kind: NCrumb.Kind = crumb.isRepository ? .repo : .folder
        return NCrumb(crumb.name, icon: Self.icon(of: crumb), kind: kind)
    }

    static func icon(of crumb: FileCrumb) -> GMIconName? {
        if crumb.kind == .workspace {
            return .appWindow
        }
        if crumb.isRepository {
            return .folderGit
        }
        return crumb.kind == .folder ? .folder : nil
    }
}
