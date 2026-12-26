import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

extension FileNode: @retroactive NTreeNode {}

/// The files of every open folder (`src/lib/views/files/FileExplorer.svelte`). Its menus, file operations and drags
/// come with part 15.
struct FilesPanel: View {
    let store: WorkspaceStore
    let files: FilesStore
    let settings: SettingsStore
    let addFolder: () -> Void
    @State private var tree = NTreeControl()
    /// How the selected row comes into view: in the middle after Select Opened File.
    @State private var reveal = NRevealPlace.nearest
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NStack(gap: .none, grow: true) {
            NPanelHeader(title: SidePanel.files.heading(workspaceName: store.workspace?.name)) {
                buttons
            }
            if let reason = files.rootError {
                NEmptyState(title: reason, variant: .panel, titleTone: .dim)
            } else {
                rows
            }
        }
        .onAppear { files.show() }
        .onDisappear { files.hide() }
    }

    @ViewBuilder
    private var buttons: some View {
        NIconButton(
            icon: .plus, label: "Add folder to workspace", iconSize: .normal, size: .compact,
            title: "Add Folder to Workspace...", action: addFolder)
        NIconButton(
            icon: .locate, label: "Select opened file", iconSize: .normal, size: .compact,
            title: files.hasOpenedFile ? "Select Opened File" : "Select Opened File (open a file first)",
            disabled: !files.hasOpenedFile, action: { selectOpenedFile() })
        NIconButton(
            icon: .chevronUp, label: "Collapse all", iconSize: .normal, size: .compact,
            action: { files.collapseAll() })
        NIconButton(
            icon: .refresh, label: "Refresh", iconSize: .medium, size: .compact, action: { refresh() })
        HidePanelButton(panel: .files, settings: settings)
    }

    private var rows: some View {
        let (changes, openPath) = (files.changes, files.openedFile)
        return NTree(
            nodes: files.nodes, label: "Files",
            expanded: Binding { [files] in files.expandedPaths } set: { [files] in files.setExpanded($0) },
            selected: Binding { [files] in files.selection.focus?.path } set: { [files] in files.setFocus($0) },
            multiple: true,
            selection: Binding { [files] in files.selection.paths.map(\.path) } set: { [files] in files.select($0) },
            reveal: reveal, empty: files.emptyWords,
            decorate: { NTreeDecoration(FileRowLook($0.entry, changes: changes, openPath: openPath)) },
            onclick: { click($0.entry) }, onkeydown: { pressed($0) }, onopen: { files.openPinned($0.entry) },
            detail: { detail(of: $0.entry) }, customIcon: { node, _ in icon(of: node.entry) }
        )
        .control(tree)
    }

    @ViewBuilder
    private func icon(of entry: TreeEntry) -> some View {
        if entry.isDir {
            NIcon(entry.isRepo ? .folderGit : .folder, size: .normal)
        } else {
            NFileIcon(view: FileIcons.view(for: entry.name, in: colorScheme))
        }
    }

    @ViewBuilder
    private func detail(of entry: TreeEntry) -> some View {
        if let branch = files.branch(of: entry) {
            NText(branch, tone: .dim, size: .xsmall, truncate: true).help("Repository on branch \(branch)")
        }
        if files.isTruncated(entry) {
            NText("5000+", tone: .dim, size: .xsmall).help("Only the first 5000 entries are shown")
        }
    }

    private func click(_ entry: TreeEntry) {
        let held = NSEvent.modifierFlags
        files.click(entry, command: held.contains(.command), shift: held.contains(.shift))
    }

    /// Shift+Up, Shift+Down and Return; the tree moves with the other keys.
    private func pressed(_ press: KeyPress) -> KeyPress.Result {
        let isPlainShift = press.modifiers.contains(.shift)
            && press.modifiers.isDisjoint(with: [.command, .control, .option])
        switch press.key {
        case .downArrow where isPlainShift, .upArrow where isPlainShift:
            files.extendSelection(by: press.key == .downArrow ? 1 : -1)
            return .handled
        // Return, and Enter on the number pad.
        case .return, KeyEquivalent("\u{3}"):
            return files.activateFocused() ? .handled : .ignored
        default:
            return .ignored
        }
    }

    private func refresh() {
        Task {
            await files.refresh()
        }
    }

    /// Opens the folders down to the file in the editor, selects it and scrolls it to the middle.
    private func selectOpenedFile() {
        Task {
            guard let path = await files.findOpenedFile() else {
                return
            }
            reveal = .center
            files.selectOnly(path)
            tree.focus()
            // By then the list has scrolled.
            try? await Task.sleep(for: .milliseconds(100))
            reveal = .nearest
        }
    }
}

extension NTreeDecoration {
    init(_ look: FileRowLook) {
        let tone: NText.Tone? =
            switch look.tone {
            case nil: nil
            case .conflict, .deleted: .danger
            case .modified: .accent
            case .added: .success
            }
        self.init(
            tone: tone, strike: look.isDeleted, badge: look.badge, cut: look.isCut, ignored: look.isIgnored,
            root: look.isFolderRoot, repo: look.isRepo, tag: look.tag, badgeTitle: look.badgeTitle, dot: look.hasDot,
            title: look.title, open: look.isOpen)
    }
}
