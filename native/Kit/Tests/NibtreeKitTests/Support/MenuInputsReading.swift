import Foundation

@testable import NibtreeKit

extension MenuInputs {
    /// Reads the current app's inputs, "tabCount=2" and "repo.busy=true".
    init(reading texts: [String]) throws {
        var fields: [String: JSONValue] = [:]
        for text in texts {
            let parts = text.split(separator: "=", maxSplits: 1)
            let value = try CoreJSON.decode(JSONValue.self, from: Data(parts[1].utf8))
            let path = parts[0].split(separator: ".").map { String($0) }
            if path.count == 2 {
                var object = fields[path[0]]?.fields ?? [:]
                object[path[1]] = value
                fields[path[0]] = .object(object)
            } else {
                fields[path[0]] = value
            }
        }
        self.init()
        let isOn = { (key: String) in fields[key]?.bool ?? false }
        let count = { (key: String) in Int(fields[key]?.number ?? 0) }
        mode = MenuMode(rawValue: fields["mode"]?.text ?? "") ?? .app
        folderCount = Int(fields["workspace"]?["folderCount"]?.number ?? 0)
        repository = fields["repo"]?.fields.map { Repository(reading: $0) }
        repositoryFile = fields["gitFile"]?.fields.map { RepositoryFile(reading: $0) }
        shownView = ShownView(rawValue: fields["shownView"]?.text ?? "") ?? .none
        editorFile = fields["activeFile"]?.fields.map { EditorFile(reading: $0) }
        dirtyCount = count("dirtyCount")
        tabCount = count("tabCount")
        closedTabCount = count("closedTabCount")
        isTabPinned = isOn("activeTabPinned")
        isLogShown = isOn("logShown")
        groups.isEnabled = fields["editorGroups"]?["enabled"]?.bool ?? false
        groups.count = Int(fields["editorGroups"]?["count"]?.number ?? 1)
        groups.focusedIndex = Int(fields["editorGroups"]?["focusedIndex"]?.number ?? 0)
        groups.canSplit = fields["editorGroups"]?["canSplit"]?.bool ?? false
        shownPanels = Set((fields["shownPanels"]?.texts ?? []).compactMap { SidePanel(rawValue: $0) })
        isLeftSideOpen = fields["leftPanel"]?.text != nil
        isLeftBarVisible = isOn("leftBarVisible")
        isRightBarVisible = isOn("rightBarVisible")
        isTerminalOpen = isOn("terminalOpen")
        isGitConsoleOpen = isOn("gitConsoleOpen")
        gitConsole = isOn("gitConsoleEnabled")
        blameGutter = isOn("blameGutter")
        theme = ThemeSetting(rawValue: fields["theme"]?.text ?? "") ?? .system
        wordWrap = isOn("wordWrap")
        stickyScroll = isOn("stickyScroll")
        minimap = isOn("minimap")
        fileIcons = FileIconMode(rawValue: fields["fileIcons"]?.text ?? "") ?? .off
        detectIndentation = isOn("detectIndentation")
        doNotDisturb = isOn("doNotDisturb")
        diffLines = fields["diffLines"]?.text.flatMap { DiffLines(rawValue: $0) }
        editor.isFocused = fields["editor"]?["focused"]?.bool ?? false
        editor.isInText = fields["editor"]?["inText"]?.bool ?? false
        editor.isWritable = fields["editor"]?["writable"]?.bool ?? false
        hasRecent = isOn("hasRecent")
    }
}

extension MenuInputs.Repository {
    fileprivate init(reading fields: [String: JSONValue]) {
        self.init()
        let count = { (key: String) in Int(fields[key]?.number ?? 0) }
        isBusy = fields["busy"]?.bool ?? false
        ahead = count("ahead")
        behind = count("behind")
        branch = fields["branch"]?.text
        isUnborn = fields["unborn"]?.bool ?? false
        operation = OpKind(word: fields["op"]?.text ?? "none")
        conflicts = count("conflicts")
        changes = count("changes")
        remotes = count("remotes")
        isOnGitHub = fields["github"]?.bool ?? false
        isBisecting = fields["bisecting"]?.bool ?? false
        remotePages = count("remoteLinks")
    }
}

extension MenuInputs.RepositoryFile {
    fileprivate init(reading fields: [String: JSONValue]) {
        self.init()
        isBusy = fields["busy"]?.bool ?? false
        isChanged = fields["changed"]?.bool ?? false
        isUntracked = fields["untracked"]?.bool ?? false
        isUnstaged = fields["unstaged"]?.bool ?? false
        isConflicted = fields["conflicted"]?.bool ?? false
        hasEditor = fields["hasEditor"]?.bool ?? false
    }
}

extension MenuInputs.EditorFile {
    fileprivate init(reading fields: [String: JSONValue]) {
        self.init()
        isDirty = fields["dirty"]?.bool ?? false
        isEditable = fields["editable"]?.bool ?? false
        markdownMode = fields["markdownMode"]?.text.flatMap { MarkdownViewMode(rawValue: $0) }
        isUntitled = fields["untitled"]?.bool ?? false
    }
}
