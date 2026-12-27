import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The slim bar of a file (Settings > Appearance > File toolbar, `src/lib/views/files/FileBar.svelte`): its path,
/// which is the Navigation Bar, and what state it is in, then Copy Path.
struct FileBar: View {
    let crumbs: NavigationCrumbs
    let parts: FileToolbar
    let isAtBottom: Bool
    let isDirty: Bool
    let tone: FileTone?
    let copyPath: () -> Void

    var body: some View {
        NToolbar(
            variant: .file, label: "File actions", placement: isAtBottom ? .bottom : .top, responsive: true,
            content: {
                if parts.breadcrumbs {
                    crumbs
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
}
