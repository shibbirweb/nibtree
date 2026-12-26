/// A line of a tab's menu.
public enum TabMenuLine: Hashable, Sendable {
    case separator
    case item(TabMenuItem)
}

public struct TabMenuItem: Hashable, Sendable {
    public enum Action: Hashable, Sendable {
        case keepOpen
        case setPinned(Bool)
        case close, closeOthers, closeRight, closeAll
        /// A path or a commit's hash.
        case copy(String)
        /// It comes with this part of the plan, and is off until then.
        case waiting(part: Int)
    }

    public let label: String
    public let action: Action
    public let isDisabled: Bool

    init(_ label: String, _ action: Action, isDisabled: Bool = false) {
        self.label = label
        self.action = action
        self.isDisabled = isDisabled
    }
}

/// The menu of a right click on a tab (`src/lib/views/editorTabMenu.ts`).
enum TabMenu {
    /// `relativePath` is a file's path in its workspace folder; `splitEditor` the setting.
    static func lines(
        for tab: EditorTab, in strip: TabStripState, relativePath: String, splitEditor: Bool
    ) -> [TabMenuLine] {
        var lines: [TabMenuLine] = tab.isPreview ? [item("Keep Open", .keepOpen)] : []
        lines += [
            item(tab.isPinned ? "Unpin Tab" : "Pin Tab", .setPinned(!tab.isPinned)), .separator,
            item("Close", .close),
            item("Close Others", .closeOthers, isDisabled: strip.others(than: tab.path).isEmpty),
            item("Close to the Right", .closeRight, isDisabled: strip.right(of: tab.path).isEmpty),
            item("Close All", .closeAll, isDisabled: strip.unpinned.isEmpty),
        ]
        let kind = TabKind(of: tab.path)
        let groups = splitEditor
            ? (kind.isFile ? [waiting("Split Right", 18), waiting("Split Down", 18)] : [])
                + [waiting("Move to Right Group", 18)]
            : []
        for part in [groups, others(tab.path, kind, relativePath: relativePath)] where !part.isEmpty {
            lines += [.separator] + part
        }
        return lines
    }

    /// What is only for tabs of this kind.
    private static func others(_ tabPath: String, _ kind: TabKind, relativePath: String) -> [TabMenuLine] {
        switch kind {
        case .file:
            return [
                waiting("Show Local History", 57), .separator, item("Copy Path", .copy(tabPath)),
                item("Copy Relative Path", .copy(relativePath)), .separator, waiting("Compare with Clipboard", 57),
                waiting("Compare with...", 57),
            ]
        case .commit(_, let commitId):
            return [item("Copy Commit Hash", .copy(commitId))]
        case .git(let tab):
            switch tab {
            case .fileHistory(_, let filePath), .lineHistory(_, let filePath, _), .compare(_, let filePath, _),
                .shelf(_, let filePath, _):
                return [item("Copy Relative Path", .copy(filePath))]
            case .reflog:
                return []
            }
        // A terminal's items come with part 49.
        case .branch, .compare, .untitled, .terminal:
            return []
        }
    }

    private static func item(
        _ label: String, _ action: TabMenuItem.Action, isDisabled: Bool = false
    ) -> TabMenuLine {
        .item(TabMenuItem(label, action, isDisabled: isDisabled))
    }

    private static func waiting(_ label: String, _ part: Int) -> TabMenuLine {
        item(label, .waiting(part: part), isDisabled: true)
    }
}

extension TabsStore {
    /// The menu of a tab in a group; nothing when it is gone.
    public func menu(of tabPath: String, in groupId: Int) -> [TabMenuLine] {
        guard let strip = groups[groupId]?.strip, let index = strip.index(of: tabPath) else {
            return []
        }
        let folder = WorkspacePaths.folder(for: tabPath, in: workspace.folders)
        return TabMenu.lines(
            for: strip.tabs[index], in: strip,
            relativePath: folder.map { WorkspacePaths.relative(to: $0.root, tabPath) } ?? tabPath,
            splitEditor: settings.preferences[Preferences.splitEditor])
    }

    /// Does what an item of it says.
    public func perform(_ action: TabMenuItem.Action, on tabPath: String, in groupId: Int) async {
        switch action {
        case .keepOpen: keep(tabPath, in: groupId)
        case .setPinned(let isPinned): setPinned(tabPath, isPinned)
        case .close: await close([tabPath], in: groupId)
        case .closeOthers: await closeOthers(than: tabPath, in: groupId)
        case .closeRight: await closeRight(of: tabPath, in: groupId)
        case .closeAll: await closeAll(in: groupId)
        case .copy(let text):
            workspace.tell(
                copyText(text)
                    ? WorkspaceNote(.success, "Copied to clipboard") : WorkspaceNote(.error, "Could not copy"))
        case .waiting: break
        }
    }
}
