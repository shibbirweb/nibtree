/// A menu of the window's header.
public enum HeaderMenu: String, Decodable, Sendable {
    /// The workspace name's: open, save, scan and close.
    case workspace
    /// The active repository's name's: every repository.
    case repository
}

/// One line of a header menu: the words of `workspaceMenu` and `repoPickerMenu` in `src/lib/views/Header.svelte`.
public enum HeaderMenuLine: Hashable, Sendable {
    case separator
    case item(HeaderMenuItem)
    /// Opens more items beside it.
    case submenu(String, [HeaderMenuItem])
}

public struct HeaderMenuItem: Hashable, Sendable {
    /// What it does. The window does what asks for a file or a folder, the store the rest.
    public enum Action: Hashable, Sendable {
        case newWindow, openFolder, openFolderInNewWindow, openWorkspaceFile, addFolder, saveWorkspace
        case removeFolder(root: String)
        case activate(repoRoot: String)
        case scan, close
        case openRecent(WindowContent)
        case openRecentInNewWindow(WindowContent)
    }

    public let label: String
    public let hint: String?
    /// Only the repositories have a place for a check mark.
    public let isChecked: Bool?
    public let action: Action

    init(_ label: String, hint: String? = nil, isChecked: Bool? = nil, _ action: Action) {
        self.label = label
        self.hint = hint
        self.isChecked = isChecked
        self.action = action
    }
}

public enum HeaderMenus {
    /// The menu of the workspace's name, the recent things first.
    public static func workspace(_ workspace: OpenWorkspace, recent: [RecentEntry] = []) -> [HeaderMenuLine] {
        let isLinked = workspace.file != nil
        var lines = recent.map { entry -> HeaderMenuLine in
            .item(HeaderMenuItem(entry.label, hint: entry.hint, .openRecent(entry.content)))
        }
        if !recent.isEmpty {
            let items = recent.map { HeaderMenuItem($0.label, hint: $0.hint, .openRecentInNewWindow($0.content)) }
            lines += [.submenu("Open Recent in New Window", items), .separator]
        }
        lines += [
            .item(HeaderMenuItem("New Window", .newWindow)),
            .item(HeaderMenuItem("Open Folder...", .openFolder)),
            .item(HeaderMenuItem("Open Folder in New Window...", .openFolderInNewWindow)),
            .item(HeaderMenuItem("Open Workspace from File...", .openWorkspaceFile)),
            .item(HeaderMenuItem("Add Folder to Workspace...", .addFolder)),
            .item(
                HeaderMenuItem(
                    isLinked ? "Save Workspace As..." : "Save Workspace to File...",
                    hint: workspace.file.map(FilePath.short), .saveWorkspace)),
        ]
        if workspace.folders.count > 1 {
            lines.append(.separator)
            lines += workspace.folders.map { folder -> HeaderMenuLine in
                .item(
                    HeaderMenuItem(
                        "Remove \"\(folder.name)\" from Workspace", hint: FilePath.short(folder.root),
                        .removeFolder(root: folder.root)))
            }
        }
        lines += [
            .separator,
            .item(HeaderMenuItem("Scan for Repositories", .scan)),
            .item(HeaderMenuItem(workspace.folders.count > 1 ? "Close Workspace" : "Close Folder", .close)),
        ]
        return lines
    }

    /// Every repository with its path, when that says more than its name, and how many files changed in it.
    public static func repositories(
        _ repositories: [RepoInfo], activeRoot: String?, statuses: [String: RepoStatus]
    ) -> [HeaderMenuLine] {
        let items = repositories.map { repository -> HeaderMenuLine in
            let count = statuses[repository.root]?.files.count ?? 0
            let path = repository.relativePath == repository.name ? "" : repository.relativePath
            let hint = [path, count > 0 ? "\(count)" : ""].filter { !$0.isEmpty }.joined(separator: " ")
            return .item(
                HeaderMenuItem(
                    repository.name, hint: hint.nonEmpty, isChecked: repository.root == activeRoot,
                    .activate(repoRoot: repository.root)))
        }
        return items + [.separator, .item(HeaderMenuItem("Scan for Repositories", .scan))]
    }

    /// The repository's own button only helps when the workspace is not simply one repository.
    public static func showsRepositories(_ workspace: OpenWorkspace, _ repositories: [RepoInfo]) -> Bool {
        repositories.count > 1 || repositories.contains { $0.root != workspace.folders.first?.root }
    }
}
