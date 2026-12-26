/// A line of the Files panel's menu.
public enum FilesMenuLine: Hashable, Sendable {
    case separator
    case item(FilesMenuItem)
}

public struct FilesMenuItem: Hashable, Sendable {
    public enum Action: Hashable, Sendable {
        case run(FileOp)
        /// Opens or closes a folder.
        case toggle
        case open, openPreview, openToSide
        case showInChanges, reveal, copyPath, copyRelativePath
        case activateRepository, initializeRepository, addFolder, removeFolder
        /// It comes with this part of the plan, and is off until then.
        case waiting(part: Int)
    }

    public let label: String
    public let action: Action
    public let isDisabled: Bool
    /// "⌘C".
    public let hint: String?
    /// It has more items beside it.
    public let isSubmenu: Bool

    init(
        _ label: String, _ action: Action, isDisabled: Bool = false, hint: String? = nil, isSubmenu: Bool = false
    ) {
        self.label = label
        self.action = action
        self.isDisabled = isDisabled
        self.hint = hint
        self.isSubmenu = isSubmenu
    }
}

/// The menus of the Files panel (`src/lib/views/files/explorerMenu.ts`): of one row, of several, and of the room below
/// them.
struct FilesMenu {
    /// What the menu has to know of the one row.
    struct Row {
        var isExpanded = false
        var isConflicted = false
        /// Its repository is the active one.
        var isActive = false
        /// It lies in a repository; nil outside of all, empty for the repository itself.
        var pathInRepository: String?
        /// Inside its workspace folder; empty for that folder.
        var relativePath = ""
        /// Settings, Layout.
        var splitEditor = true
    }

    let canPaste: Bool

    private static func waiting(_ label: String, _ part: Int, isSubmenu: Bool = false) -> FilesMenuLine {
        .item(FilesMenuItem(label, .waiting(part: part), isDisabled: true, isSubmenu: isSubmenu))
    }

    private static func item(
        _ label: String, _ action: FilesMenuItem.Action, isDisabled: Bool = false
    ) -> FilesMenuLine {
        .item(FilesMenuItem(label, action, isDisabled: isDisabled))
    }

    /// The file operations, each group after a line.
    private func operations(on targets: [TreeEntry]) -> [FilesMenuLine] {
        FileOps.groups(for: targets, canPaste: canPaste).flatMap { group -> [FilesMenuLine] in
            [.separator]
                + group.map { item -> FilesMenuLine in
                    .item(
                        FilesMenuItem(
                            item.op.label, .run(item.op), isDisabled: item.isDisabled,
                            hint: item.op.keys.map { KeyText.symbols($0) }))
                }
        }
    }

    func lines(forSeveral targets: [TreeEntry]) -> [FilesMenuLine] {
        let isPair = targets.count == 2 && !targets.contains(where: \.isDir)
        let operations = operations(on: targets)
        return isPair
            ? [Self.waiting("Compare Selected", 57)] + operations : [FilesMenuLine](operations.dropFirst())
    }

    /// Below the rows: into the workspace folder.
    func lines(below root: TreeEntry) -> [FilesMenuLine] {
        [FilesMenuLine](operations(on: [root]).dropFirst())
    }

    func lines(for entry: TreeEntry, _ row: Row) -> [FilesMenuLine] {
        var lines: [FilesMenuLine]
        if entry.deleted {
            lines = [Self.item("Show in Changes", .showInChanges)]
            if !entry.isDir {
                lines.append(Self.waiting("Show Local History", 57))
            }
        } else {
            lines = entry.isDir ? Self.folderLines(entry, row) : Self.fileLines(row)
        }
        lines += operations(on: [entry])
        if let path = row.pathInRepository, !path.isEmpty, !entry.deleted {
            lines += [.separator, Self.waiting("Add to .gitignore", 28, isSubmenu: true)]
        }
        if !entry.deleted {
            lines += [
                .separator, Self.item(RevealWords.label(platform: "macOS"), .reveal),
                Self.waiting("Open in Integrated Terminal", 49),
            ]
        }
        return lines + [
            .separator, Self.item("Copy Path", .copyPath),
            Self.item("Copy Relative Path", .copyRelativePath, isDisabled: row.relativePath.isEmpty),
        ]
    }

    private static func folderLines(_ entry: TreeEntry, _ row: Row) -> [FilesMenuLine] {
        var lines = [item(row.isExpanded ? "Collapse" : "Expand", .toggle), waiting("Show Recently Deleted", 57)]
        if entry.isRepo {
            lines.append(
                item(
                    row.isActive ? "Active Repository" : "Set as Active Repository", .activateRepository,
                    isDisabled: row.isActive))
        } else if row.pathInRepository == nil {
            lines.append(item("Initialize Repository Here", .initializeRepository))
        }
        if entry.isFolderRoot {
            lines += [
                .separator, item("Add Folder to Workspace...", .addFolder),
                item("Remove Folder from Workspace", .removeFolder),
            ]
        }
        return lines
    }

    private static func fileLines(_ row: Row) -> [FilesMenuLine] {
        var lines = [item("Open", .open), item("Open Preview", .openPreview)]
        if row.splitEditor {
            lines.append(item("Open to the Side", .openToSide))
        }
        lines.append(waiting("Show Local History", 57))
        if row.isConflicted, row.pathInRepository != nil {
            lines.append(waiting("Resolve Conflict...", 39))
        }
        return lines + [.separator, waiting("Select for Compare", 57)]
    }
}
