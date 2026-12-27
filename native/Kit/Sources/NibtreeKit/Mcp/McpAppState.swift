extension McpWindow {
    /// What `get_app_state` says (`src/lib/mcp/appState.ts`). What this app does not have yet is left out.
    var state: JSONValue {
        let shown = tabs.shown
        let panels = settings.state.panels
        return .object([
            "workspace": workspace.workspace.map { self.json(of: $0) } ?? .null,
            "repositories": .array(workspace.repositories.map { self.json(of: $0) }),
            "activeRepository": workspace.activeRepository.map { self.json(ofActive: $0) } ?? .null,
            "tabs": .array(tabs.all.map { self.json(of: $0) }),
            "tabOnScreen": .maybe(shown),
            "shownView": .string(menuInputs().shownView.rawValue),
            "leftPanel": .maybe(panels.left?.rawValue),
            "filesPanelOpen": .bool(panels.shown.contains(.files)),
            "theme": .string(settings.preferences[Preferences.theme].rawValue),
            "darkMode": .bool(isDark()),
            "dialog": dialog.map { self.json(of: $0) } ?? .null,
        ])
    }

    private func json(of dialog: Dialog) -> JSONValue {
        let names: [String: JSONValue] = ["kind": .string(dialog.kind), "title": .maybe(dialog.title)]
        return .object(names.merging(dialog.details) { name, _ in name })
    }

    private func json(of open: OpenWorkspace) -> JSONValue {
        let roots = workspace.repositories.map(\.root)
        let folders = open.folders.map { folder -> JSONValue in
            .object([
                "root": .string(folder.root), "name": .string(folder.name),
                "repoRoots": .texts(roots.filter { WorkspacePaths.isInside(folder.root, $0) }),
            ])
        }
        return .object([
            "name": .string(open.name), "workspaceFile": .maybe(open.file), "folders": .array(folders),
        ])
    }

    private func json(of repository: RepoInfo) -> JSONValue {
        let status = workspace.statuses[repository.root]
        return .object([
            "root": .string(repository.root), "name": .string(repository.name),
            "branch": .maybe(status?.head.branch),
            "changes": status.map { JSONValue.count($0.files.count) } ?? .null,
            "submodule": .bool(repository.submodule), "worktree": .bool(repository.worktree),
        ])
    }

    private func json(ofActive repository: RepoInfo) -> JSONValue {
        let status = workspace.activeStatus
        let head = status?.head
        let files = status?.files ?? []
        let changes: [String: JSONValue] = [
            "staged": .count(files.filter { $0.staged != nil }.count),
            "unstaged": .count(files.filter { $0.unstaged != nil && $0.unstaged != .untracked }.count),
            "untracked": .count(files.filter { $0.unstaged == .untracked }.count),
            "conflicted": .count(files.filter(\.conflicted).count),
        ]
        return .object([
            "root": .string(repository.root), "name": .string(repository.name), "branch": .maybe(head?.branch),
            "detached": .bool(head.map { $0.branch == nil && !$0.unborn } ?? false),
            "headCommit": .maybe(head?.shortId), "unborn": .bool(head?.unborn ?? false),
            "upstream": .maybe(head?.upstream), "ahead": .count(head?.ahead ?? 0),
            "behind": .count(head?.behind ?? 0), "operation": .string(status?.op.kind.word ?? "none"),
            "changes": .object(changes), "busy": .maybe(workspace.busy),
        ])
    }

    private func json(of tab: EditorTab) -> JSONValue {
        let kind =
            switch TabKind(of: tab.path) {
            case .file: "file"
            case .untitled: "untitled"
            case .terminal: "terminal"
            case .commit: "commit"
            case .git: "git"
            case .branch: "branch"
            case .compare: "compare"
            }
        return .object([
            "path": .string(tab.path), "kind": .string(kind), "dirty": .bool(tab.isDirty),
            "preview": .bool(tab.isPreview),
        ])
    }
}
